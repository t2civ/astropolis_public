# base_ai.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
@abstract
class_name BaseAI
extends RefCounted

## Abstract base for AI classes paired 1-to-1 with a [Proxy].
##
## Concrete subclasses ([FacilityBaseAI], [PlayerBaseAI], [TraderBaseAI])
## declare a typed [code]proxy[/code] field and drive AI logic on the proxy
## thread. To write custom AI, extend a [code]*BaseAI[/code] class and add
## [code]const OVERRIDE_AI := true[/code]; see [PlayerCustomAI] for the
## template. A custom AI that does heavy per-interval work should poll
## [code]_stop[/code] and return promptly when it is true, so it never holds
## the proxy thread past a stop request.[br][br]
##
## AIs should *never* name a table entity by name, e.g., RESOURCE_ELECTRICITY.
## Instead, use tags defined in individual table `ai_tags` fields. These are
## used to populate this class's dictionaries: [member _tag_resources], [member
## _tag_operations], and [member _tag_modules]. (More table dictionaries can be
## added if needed.)[br][br]
##
## WARNING: Lives on the proxy thread. AI instances exist only on peers that
## run the AI for their entity (typically the owning player); peers that don't
## run it have no AI instance for that entity.


## Time between [method process_ai_interval] calls. Mirrors [constant Proxy.INTERVAL].
const INTERVAL := Proxy.INTERVAL

## ivoyager save/load category. AI instances are rebuilt on game load. Persisted
## members are listed by the concrete [code]*BaseAI[/code] subclass in its
## [code]PERSIST_PROPERTIES[/code] (interval timing + strategy state); this keeps
## [code]PERSIST_PROPERTIES2[/code] free for a [code]*CustomAI[/code] subclass to
## persist its own added state.
const PERSIST_MODE := IVGlobal.PERSIST_PROCEDURAL


## True where every base AI holds each knob it would set from what the markets bring at its seed,
## deciding only from what its entity is: its capability, its role and its player's directives. A
## bench's option, so that a check of self-regulation reads the server alone (AI_ARCHITECTURE.md,
## "Proving an AI"); a custom AI's decisions honor it as the base AIs' do. The traders trade as
## ever: their orders are trade itself, and no trade at all is a diagnostic, never a test. Set it
## before a game starts, or with the sim paused.
static var held_at_seeds := false

@warning_ignore_start("unused_private_class_variable") # used by subclasses
## Mirrors the proxy thread's stop state, set by the proxy server from the engine's
## thread-stop signals. A long-running AI override (e.g. a heavy per-resource loop) should
## poll this and return promptly when true, so it never holds the proxy thread past a stop
## request. Read-only for AI subclasses.
static var _stop := true
## Populated from resources.tsv field `ai_tags`. Provides resource types for
## any table tag. E.g. ELECTRICITY = [0] since it is the only resource with
## this tag.
static var _tag_resources: Dictionary[StringName, PackedInt32Array]
## Populated from operations.tsv field `ai_tags`. Provides operation types for
## any table tag.
static var _tag_operations: Dictionary[StringName, PackedInt32Array]
## Populated from modules.tsv field `ai_tags`. Provides module types for any
## table tag.
static var _tag_modules: Dictionary[StringName, PackedInt32Array]


## What this AI draws by chance from, settled by the game's seed and its proxy's name, so that games
## of one seed draw alike: start a key of [method Utils.draw_uniform] with it, never the engine's
## generator. Set by ProxyServer before [method bind_proxy], in a new game and after a load.
var draw_seed := 0

var _last_interval := -INF
var _next_interval := -INF
var _ordinal_qtr := -1


static func _populate_tags() -> void:
	_populate_table_tags(&"resources", _tag_resources)
	_populate_table_tags(&"operations", _tag_operations)
	_populate_table_tags(&"modules", _tag_modules)


static func _populate_table_tags(table_name: StringName,
		tag_dict: Dictionary[StringName, PackedInt32Array]) -> void:
	var field_column: Array[Array] = IVTableData.get_db_field_array(table_name, &"ai_tags")
	for type in field_column.size():
		var tags: Array[StringName] = field_column[type]
		if !tags:
			continue
		for tag in tags:
			if tag_dict.has(tag):
				tag_dict[tag].append(type)
			else:
				tag_dict[tag] = PackedInt32Array([type])


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _init() -> void:
	IVStateManager.about_to_free_procedural_nodes.connect.call_deferred(_clear_for_destruction)
	if !_tag_resources:
		_populate_tags()


## Override to null every outgoing Proxy / BaseAI ref. Both sides of a 2-cycle
## should clear — redundant on success, robust under refactoring.
func _clear_for_destruction() -> void:
	pass


## Required override. Stores [param proxy] in the subclass's typed
## [code]proxy[/code] field. Called by [code]ProxyServer[/code] immediately
## after AI instantiation.
@abstract func bind_proxy(_proxy: Proxy) -> void


## Required override. Called once per process lifetime after the paired
## [Proxy] has had its cross-proxy refs resolved by the server. Override to
## resolve cross-AI refs (via the [ProxyBus] AI registries) and to
## perform one-time AI setup. Runs again on the fresh post-load instance
## after a game load. Idempotent overrides required.
@abstract func ai_init() -> void


## Required override. Called once per [constant INTERVAL] of game time, on a grid
## of this AI's own staggered against every other's, with [param _delta] the game
## time since the last. Most component data changes every [constant INTERVAL], so
## this is the recommended place for AI logic.
@abstract func process_ai_interval(_delta: float) -> void


## Optional override. Called when the proxy's [member Proxy.ordinal_qtr] advances
## (after the interval hook where both come at once, so component histories are
## current).
func process_ai_new_quarter() -> void:
	pass


# **************************** INTERNAL PRIVATE *******************************
# Don't override!

## When this AI's next interval comes due, -INF before its first. Called by
## ProxyServer.
func get_next_interval_time() -> float:
	return _next_interval


## Runs [method process_ai_interval] at [param time] where the interval due at
## [param due] is still this AI's next, and returns when the next comes due; INF
## where it isn't. The first only staggers this AI's grid, running nothing. Called
## by ProxyServer as the interval comes due.
func run_ai_interval(due: float, time: float) -> float:
	if due != _next_interval:
		return INF
	if _next_interval == -INF:
		_last_interval = time
		# stagger AI processing
		_next_interval = Utils.get_next_grid_time(time, INTERVAL,
				Utils.draw_uniform([draw_seed, &"interval"]))
		return _next_interval
	var delta := time - _last_interval
	_last_interval = time
	while _next_interval <= time:
		_next_interval += INTERVAL
	process_ai_interval(delta)
	return _next_interval


## Fires [method process_ai_new_quarter] where [param ordinal_qtr], the proxy's
## quarter, has advanced since the last call. Called by ProxyServer each tick.
func check_ai_quarter(ordinal_qtr: int) -> void:
	if _ordinal_qtr == ordinal_qtr:
		return
	assert(_ordinal_qtr < ordinal_qtr)
	var is_new_quarter := _ordinal_qtr != -1 # adopt the first quarter without firing
	_ordinal_qtr = ordinal_qtr
	if is_new_quarter:
		process_ai_new_quarter()
