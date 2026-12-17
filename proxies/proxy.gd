# proxy.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
@abstract
class_name Proxy
extends RefCounted

## Base class for entity proxies between AI/GUI clients and the game server.
##
## All GUI and in-game AI interaction with game internals goes through a
## [Proxy]. Subclasses ([FacilityProxy], [PlayerProxy], [LocusProxy],
## [JoinProxy], [TraderProxy], [MarketProxy]) declare the
## API. Sync plumbing and concrete instantiation live on server-side entities.
##
## A value its AI sets through a proxy setter may be [i]held[/i] off auto, as a human player's
## GUI holds what its human moves: its [code]hold_*[/code] method sets the value, the setter then
## leaves it alone, and its [code]release_*[/code] method returns it to auto, for the AI to set
## again. The proxy keeps and persists each held value. A held value is one a human can set, so an
## AI must set it too, since on auto nothing else does.
##
## A facility or a locus is a GUI selection: [IVSelectionManager] calls its
## [code]get_selection_*[/code] hooks on the main thread, and an [IVBody] with a locus is selected
## as one (see [AstroSelectionManager]).
##
## WARNING: Lives on the proxy thread. Containers and many methods are not
## threadsafe; accessing non-container properties is safe. An array a getter returns by reference
## is the proxy's own, which another thread may read while this one writes it: copy one only with
## [code]slice()[/code], and off this thread read it only by element. A [code]duplicate()[/code]
## shares its buffer, which the proxy's next write copies under other threads' reads, now and
## then giving one the wrong size; and
## [code]str()[/code], JSON, [code]var_to_bytes()[/code] or an engine call that takes it off this
## thread shares it too, which can corrupt memory.


## Field selectors for [method get_operations_items] (bit flags; OR together).
## Operation-level bits (0-8) select per-operation fields and treat the type
## argument as an operation_type; module-level bits (9-16) select per-module
## aggregates and treat type as a module_type. Don't mix the two groups in one
## call. Rate fields may be NAN where not applicable; FLAGS returns the
## operation's bidirectional flag int (facility hosts only).
enum OperationsItems {
	UTILIZATION = 1,
	ELECTRICITY = 1 << 1,
	REVENUE = 1 << 2,
	GROSS_MARGIN = 1 << 3,
	FUEL_RATE = 1 << 4,
	EXTRACTION_RATE = 1 << 5,
	MASS_CONVERSION_RATE = 1 << 6,
	COMPUTATION = 1 << 7,
	FLAGS = 1 << 8,
	MODULE_UTILIZATION = 1 << 9,
	MODULE_ELECTRICITY = 1 << 10,
	MODULE_REVENUE = 1 << 11,
	MODULE_GROSS_MARGIN = 1 << 12,
	MODULE_FUEL_RATE = 1 << 13,
	MODULE_EXTRACTION_RATE = 1 << 14,
	MODULE_MASS_CONVERSION_RATE = 1 << 15,
	MODULE_COMPUTATION = 1 << 16,
}


const INTERVAL := 7.0 * IVUnits.DAY ## AI tick interval. See [constant BaseAI.INTERVAL].
## The deciles a population's people are divided into by their means, equal in heads; a decile's
## index runs best off first (POPULATION_MODEL.md, "Demographics", inequality).
const N_DECILES := 10

## ivoyager save/load category. A Proxy persists NONE of its server data — Net
## components and scalar fields all re-flow from the server entity via
## _set_network_init() + dirty-sync. A subclass DOES persist its cross-proxy
## references (and the few relationship scalars a peer sets), so save/load relinks
## the proxy graph directly instead of re-resolving it, and the values held off
## auto; list those in the subclass's PERSIST_PROPERTIES. Never persist a Net
## component or entity data.
const PERSIST_MODE := IVGlobal.PERSIST_PROCEDURAL


static var proxy_bus: ProxyBus ## Shared [ProxyBus] for proxy-thread signals and data.

@warning_ignore_start("unused_private_class_variable")
# Add more as convenience values. Include index guards for public use.
static var n_resources: int ## Number of resource types.
static var _base_class_instantiated := false

# FIXME: Change below to public "convenience" values or remove...
static var _times: Array = IVGlobal.times
static var _date: Array = IVGlobal.date
static var _clock: Array = IVGlobal.clock
static var _db_tables := IVTableData.db_tables
static var _table_n_rows: Dictionary = IVTableData.table_n_rows
@warning_ignore_restore("unused_private_class_variable")


var proxy_id := -1  ## Index into [member ProxyBus.proxies].
var entity_type := -1  ## Entity type tag; set by the server-side proxy.
var name := &""  ## Unique, immutable identifier (e.g. [code]&"PLAYER_NASA"[/code]).
var gui_name := ""  ## Display name; mutable. Empty player gui_name hides from GUI.
## Quarterly clock as [code]year * 4 + (quarter - 1)[/code]; -1 until the entity's first tick.
var ordinal_qtr := -1
## True once this proxy's cross-proxy refs are wired and one-time setup has run;
## the server ticks AI only after. Proxy-thread state.
var proxy_ready := false


@warning_ignore_start("unused_private_class_variable") # used by subclasses
var _dirty := 0
# Refs in place (resolved on new game/runtime; pre-set on load — save relinked them).
var _refs_wired := false
@warning_ignore_restore("unused_private_class_variable")


# ***************************** CREATE & STATIC *******************************

## Returns a [Proxy] by [param proxy_name], or null if doesn't exist. Call on
## proxy thread only!
static func get_proxy_by_name(proxy_name: StringName) -> Proxy:
	return proxy_bus.proxies_by_name.get(proxy_name)


static func _on_base_class_instantiated() -> void:
	n_resources = _table_n_rows[&"resources"]



# ************************* VIRTUAL & IMPLEMENTATION **************************

func _init() -> void:
	IVStateManager.about_to_free_procedural_nodes.connect.call_deferred(_clear_for_destruction)
	if !_base_class_instantiated:
		_base_class_instantiated = true
		_on_base_class_instantiated()


## Runtime mid-game removal entry point. Subclass overrides MUST chain to
## [code]super.remove()[/code] so cycles are broken outside of quit.
func remove() -> void:
	_clear_for_destruction()


## Override to null every outgoing Proxy/Resource ref. Both sides of a
## 2-cycle should clear — redundant on success, robust under refactoring.
func _clear_for_destruction() -> void:
	pass


## Called once by ProxyServer when this proxy becomes ready (cross-proxy refs
## wired). Override to derive non-ref state from those refs (e.g. a cached
## texture from the hosting locus's body). Runs again on the fresh post-load instance;
## idempotent overrides required.
func _on_ready() -> void:
	pass


## Initializes this proxy from a server-supplied init payload. Modders: Don't touch this!
@abstract func _set_network_init(data: Array) -> void


## Applies a server-supplied dirty payload. Modders: Don't touch this!
@abstract func _sync_server_dirty(data: Array) -> void


## Flushes proxy-side dirty state back to the server. Modders: Don't touch this!
@abstract func _sync_ai_changes() -> void



# ***************************** THREAD-SAFE READ ******************************

## Returns true if this proxy contributes development statistics
## (population, economy, power, manufacturing, etc.). Default false.
func has_development() -> bool:
	return false


## Returns true if this proxy participates in markets. Default false.
func has_markets() -> bool:
	return false


## Returns true if this proxy carries inventory state (resource stocks,
## contracts). Default false.
func has_inventory() -> bool:
	return false


# Development totals. Default 0.0; the developed proxies (Facility, Player,
# Locus, Join) override with values combined from their components.

## Returns the development "population" total, optionally of a specific [param population_type]
## (-1 for total), each person counted once, where they are: the residents but for those lent as
## staff and crew to the facilities their polity staffs from them, and the staff on loan and crew
## who work here. A type the populations table labels [code]nonsentient[/code] counts only if
## [param _include_nonsentient]; the development panel's total leaves those types out.
func get_development_population(_population_type := -1, _include_nonsentient := true) -> float:
	return 0.0


## Returns the development "economy" total (gross output).
func get_development_economy() -> float:
	return 0.0


## Returns the development "power" total (electrical generation).
func get_development_power() -> float:
	return 0.0


## Returns the development "manufacturing" total.
func get_development_manufacturing() -> float:
	return 0.0


## Returns the development "constructions" total (mass constructed).
func get_development_constructions() -> float:
	return 0.0


## Returns the development "computation" total.
func get_development_computation() -> float:
	return 0.0


## Returns the development "information" total.
func get_development_information() -> float:
	return 0.0


## Returns the development "bioproductivity" total.
func get_development_bioproductivity() -> float:
	return 0.0


## Returns the development "biomass" total.
func get_development_biomass() -> float:
	return 0.0


## Returns the development "biodiversity" metric: the effective number of species, exp(H'),
## at least 1.
func get_development_biodiversity() -> float:
	return 0.0


## Returns the [member name] of this proxy's [LocusProxy], or
## [code]&""[/code] if not applicable.
func get_locus_name() -> StringName:
	return &""


## Returns the name of the [IVBody] of this proxy's [LocusProxy], or [code]&""[/code] if not
## applicable.
func get_body_name() -> StringName:
	return &""


## Returns the body flags of this proxy's [LocusProxy] (see ivoyager
## [code]IVBody.BodyFlags[/code]), or 0 if not applicable.
func get_body_flags() -> int:
	return 0


## Returns the [member name] of this proxy's [PlayerProxy], or
## [code]&""[/code] if not applicable.
func get_player_name() -> StringName:
	return &""


## Returns the player class index for this proxy's [PlayerProxy], or
## -1 if not applicable.
func get_player_class() -> int:
	return -1


## Returns the polity name for this proxy, or [code]&""[/code] if not
## applicable.
func get_polity_name() -> StringName:
	return &""


## Returns this proxy's facilities. proxy thread only! Default empty.
func get_facilities() -> Array[Proxy]:
	return []


## Returns the [MarketProxy], or null if not applicable.
func get_market() -> MarketProxy:
	return null


# Operations data (read-only). Default empty/false; the developed proxies
# override. [method get_operations_items] returns the selected fields indexed by
# [enum OperationsItems].

## True if this proxy reports per-operation financial metrics (revenue, margin).
func has_financials() -> bool:
	return false


## True if [param module_type] (and any of its operations) has nonzero
## capacity or interest at this proxy.
func is_operations_of_interest_module(_module_type: int) -> bool:
	return false


## Returns the [enum OperationsItems] fields selected by [param _items_mask] for
## [param _type], as an untyped Array in ascending bit order — or an empty array
## if this proxy has no operations. See [enum OperationsItems] for the type/mask
## contract.
func get_operations_items(_type: int, _items_mask: int) -> Array:
	return []


# Per-operation scalars (read-only). Default 0.0/false; developed proxies
# override. Rate fields may be NAN where not applicable.

## Returns the capacity (maximum run rate) of operation [param operation_type].
## The key capability signal: nonzero capacity means the proxy can run it.
func get_operations_capacity(_operation_type: int) -> float:
	return 0.0


## Returns the per-operation capacities array, or empty if this proxy has no
## operations. Read-only reference; do not mutate.
func get_operations_capacities() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the current run rate of operation [param operation_type].
func get_operations_run_rate(_operation_type: int) -> float:
	return 0.0


## Returns the per-operation run rates array, or empty if this proxy has no
## operations. Read-only reference; do not mutate.
func get_operations_run_rates() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the effective rate of operation [param operation_type] (output actually
## realized; may be below the run rate).
func get_operations_effective_rate(_operation_type: int) -> float:
	return 0.0


## Returns the per-operation effective rates array, or empty if this proxy has no
## operations. Read-only reference; do not mutate.
func get_operations_effective_rates() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns utilization (run rate / capacity) of operation [param operation_type].
func get_operations_utilization(_operation_type: int) -> float:
	return 0.0


## Returns the revenue rate of operation [param operation_type], or NAN if this
## proxy reports no financials.
func get_operations_revenue_rate(_operation_type: int) -> float:
	return 0.0


## Returns the per-operation revenue rates array, or empty if this proxy has no
## operations or no financials. Read-only reference; do not mutate.
func get_operations_revenue_rates() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the cost-of-goods-sold rate of operation [param operation_type], or NAN
## if this proxy reports no financials.
func get_operations_cogs_rate(_operation_type: int) -> float:
	return 0.0


## Returns the per-operation cost-of-goods-sold rates array, or empty if this
## proxy has no operations or no financials. Read-only reference; do not mutate.
func get_operations_cogs_rates() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the gross margin of operation [param operation_type], or NAN if
## undefined (no financials, or a non-facility with zero revenue).
func get_operations_gross_margin(_operation_type: int) -> float:
	return 0.0


## Returns the electricity rate of operation [param operation_type] (negative =
## consumer). If [param positive_only], consumers are clamped to 0.0.
func get_operations_electricity_rate(_operation_type: int, _positive_only := false) -> float:
	return 0.0


## Returns the extraction rate of operation [param operation_type].
func get_operations_extraction_rate(_operation_type: int) -> float:
	return 0.0


## Returns the mass-conversion rate of operation [param operation_type].
func get_operations_mass_conversion_rate(_operation_type: int) -> float:
	return 0.0


## Returns the fuel rate of operation [param operation_type].
func get_operations_fuel_rate(_operation_type: int) -> float:
	return 0.0


## Returns the manufacturing rate of operation [param operation_type]. If
## [param positive_only], consumers are clamped to 0.0.
func get_operations_manufacturing(_operation_type: int, _positive_only := false) -> float:
	return 0.0


## Returns the computation rate of operation [param operation_type]. If
## [param positive_only], consumers are clamped to 0.0.
func get_operations_computation(_operation_type: int, _positive_only := false) -> float:
	return 0.0


## True if operation [param operation_type] can be run at this proxy (facility
## capability; always false for non-facility proxies).
func is_operations_can_have(_operation_type: int) -> bool:
	return false


## True if operation [param operation_type] is of interest here (runnable at a
## facility, or nonzero capacity at an aggregate).
func is_operations_of_interest(_operation_type: int) -> bool:
	return false


# Per-module scalars (read-only). Default 0.0/0/false; developed proxies override.

## Returns the module count of [param module_type] (sum of its operations' capacities).
func get_operations_module_number(_module_type: int) -> float:
	return 0.0


## Returns the number of operations belonging to [param module_type].
func get_operations_n_operations_in_module(_module_type: int) -> int:
	return 0


## Returns the capacity-weighted utilization of [param module_type].
func get_operations_module_utilization(_module_type: int) -> float:
	return 0.0


## Returns the total electricity rate of [param module_type].
func get_operations_module_electricity(_module_type: int) -> float:
	return 0.0


## Returns the total revenue rate of [param module_type], or NAN if no financials.
func get_operations_module_revenue(_module_type: int) -> float:
	return 0.0


## Returns the total cost-of-goods-sold rate of [param module_type], or NAN if no
## financials.
func get_operations_module_cogs_rate(_module_type: int) -> float:
	return 0.0


## Returns the gross margin of [param module_type], or NAN if undefined.
func get_operations_module_gross_margin(_module_type: int) -> float:
	return 0.0


## Returns the total extraction rate of [param module_type].
func get_operations_module_extraction_rate(_module_type: int) -> float:
	return 0.0


## Returns the total mass-conversion rate of [param module_type].
func get_operations_module_mass_conversion_rate(_module_type: int) -> float:
	return 0.0


## Returns the total fuel rate of [param module_type].
func get_operations_module_fuel_rate(_module_type: int) -> float:
	return 0.0


## Returns the total computation rate of [param module_type].
func get_operations_module_computation(_module_type: int) -> float:
	return 0.0


## True if [param module_type] can be run at this proxy (facility capability;
## always false for non-facility proxies).
func is_operations_can_have_module(_module_type: int) -> bool:
	return false


# Per-resource market flows (read-only), in sim units per second. Default 0.0/empty;
# developed proxies override. An aggregate sums its facilities'.

## Returns what the facility's own market passes of [param _resource_type] to its users,
## averaged over its time horizon: its use where it is non-unitary, and nothing where it is
## unitary, since a unitary facility books only what it trades (FINANCIAL_MODEL.md, "Unitary and
## non-unitary facilities").
func get_operations_internal_volume(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource internal volumes array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_internal_volumes() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns what [method get_operations_internal_volume] and
## [method get_operations_bought_rate] of [param _resource_type] are worth to the facility, each
## unit at its local price read within its band, in dollars per second. At an aggregate, over the
## two rates it is what a unit is worth on average.
func get_operations_volume_value(_resource_type: int) -> float:
	return 0.0


## Returns the price level where the facility is, or its facilities are: of every resource that
## moves through it, its internal volume and what it bought. A facility's is its price index,
## chained each quarter since the game's start, which counts in game-start dollars; an aggregate's
## averages its facilities' in logs, each weighted by what moves through it is worth to it
## ([method get_operations_volume_value]), so no few facilities move it far, though it moves as
## that worth shifts among facilities whose levels differ. NAN where nothing moves.
func get_operations_price_level() -> float:
	return NAN


## Returns what the facility took in of [param _resource_type] from deliveries, averaged over
## its time horizon. At an aggregate, less [method get_operations_sold_rate] it is the net trade
## across the aggregate's boundary: what its facilities trade among themselves cancels.
func get_operations_bought_rate(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource bought rates array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_bought_rates() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns what the facility delivered of [param _resource_type], averaged over its time horizon.
func get_operations_sold_rate(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource sold rates array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_sold_rates() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns 1.0 where the facility deals in [param _resource_type]
## ([constant FacilityProxy.InventoryFlags.IS_MARKET]), else 0.0; at an aggregate, how many of
## its facilities do.
func get_operations_market_count(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource market counts array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_market_counts() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns what the facility holds of [param _resource_type] in its stores. At an aggregate, the
## sum: a locus's is what its market's holders hold, the stock of its market report
## (PRODUCTION_MODEL.md, "What the facility publishes").
func get_operations_stock(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource stocks array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_stocks() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the facility's critical level of [param _resource_type], the stock its operations' and
## its residents' existence needs until resupply can land. At an aggregate, the sum.
func get_operations_critical_level(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource critical levels array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_critical_levels() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the facility's desired level of [param _resource_type], the stock it aims at. At an
## aggregate, the sum.
func get_operations_desired_level(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource desired levels array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_desired_levels() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns all the facility's use of [param _resource_type] per second, averaged over its time
## horizon, unitary or not (compare [method get_operations_internal_volume]). At an aggregate, the
## sum.
func get_operations_use(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource uses array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_uses() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the most the facility's plant in service makes of [param _resource_type] per second at
## full run, its inputs supplied. At an aggregate, the sum, where against
## [method get_operations_use] it says whether the plant in service could meet the use without
## plant laid up.
func get_operations_production_capacity(_resource_type: int) -> float:
	return 0.0


## Returns the per-resource production capacities array, or empty if this proxy has no operations.
## Read-only reference; do not mutate.
func get_operations_production_capacities() -> PackedFloat64Array:
	return PackedFloat64Array()


# Financials data (read-only). Default 0.0/empty; Facility, Player, and
# player-specific Join proxies override. "lfq" = last four quarters.

## Returns revenue summed over the last four quarters.
func get_financials_revenue_lfq() -> float:
	return 0.0


## Returns gross output (producer revenue) summed over the last four quarters.
func get_financials_gross_output_lfq() -> float:
	return 0.0


## Returns cost of goods sold summed over the last four quarters.
func get_financials_cost_of_goods_sold_lfq() -> float:
	return 0.0


## Returns revenue accumulated so far in the current (incomplete) quarter.
func get_financials_revenue() -> float:
	return 0.0


## Returns gross output accumulated so far in the current (incomplete) quarter.
func get_financials_gross_output() -> float:
	return 0.0


## Returns cost of goods sold accumulated so far in the current (incomplete) quarter.
func get_financials_cost_of_goods_sold() -> float:
	return 0.0


## Returns the per-quarter revenue history (oldest first), or an empty array.
func get_financials_revenue_history() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the per-quarter gross-output history (oldest first), or an empty array.
func get_financials_gross_output_history() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the per-quarter cost-of-goods-sold history (oldest first), or empty.
func get_financials_cost_of_goods_sold_history() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the derived subtotals array (revenue, cost-of-goods, gross-output,
## gross-profit, net-cash-flow), or empty.
func get_financials_subtotals() -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the sparse line-item dict (key -> value; see [method Utils.get_line_item_key]), or
## empty.
func get_financials_accountings() -> Dictionary[int, float]:
	return {}


## Returns the per-quarter history of the line item kept under [param _key] (oldest first; see
## [method Utils.get_line_item_key]), or empty.
func get_financials_accounting_history(_key: int) -> PackedFloat64Array:
	return PackedFloat64Array()


## Returns the keys of line item [param _line_item_type], one kept per counterparty, that hold a
## value this quarter or in the history, in the order of their counterparties' ids (see
## [method Utils.get_line_item_key]), or empty.
func get_financials_counterparty_keys(_line_item_type: int) -> Array[int]:
	return []


# Population data (read-only). Default 0.0/empty; developed proxies override. A facility
# answers for its residents, and a locus, player or join for those of the facilities it
# aggregates, its rates and shares derived from their sums (POPULATION_MODEL.md, "What players
# and AIs do"). Where population_type may be -1, the getter answers for all types together. A
# getter that counts people takes include_nonsentient, true by default: a type the populations
# table labels nonsentient counts only where it is true (POPULATION_MODEL.md, "Kinds of
# population"), and the label is read nowhere else.

## Returns the population count for [param population_type], or the total across
## all types if -1, a nonsentient type's people only if [param _include_nonsentient]. Safe
## default on an out-of-range index.
func get_population_number(_population_type := -1, _include_nonsentient := true) -> float:
	return 0.0


## Returns how many of [param population_type] are owned, or of all types if -1: an owned
## population's means are its owner's, and its treasuries' transfers pass it by
## (POPULATION_MODEL.md, "Owned populations"). A nonsentient type's people count only if
## [param _include_nonsentient]. Safe default on an out-of-range index.
func get_population_owned_number(_population_type := -1, _include_nonsentient := true) -> float:
	return 0.0


## Returns how many of [param population_type] are in its [param age_group], one of the
## type's eight (see POPULATION_MODEL.md, "Demographics"). Safe default on an out-of-range
## index.
func get_population_age_group_number(_population_type: int, _age_group: int) -> float:
	return 0.0


## Returns how many of [param population_type] are in life [param stage], an
## [enum Enums.LifeStages], or of all types if -1, a nonsentient type's people only if
## [param _include_nonsentient]. Safe default on an out-of-range index.
func get_population_stage_number(_population_type: int, _stage: int,
		_include_nonsentient := true) -> float:
	return 0.0


## Returns the births per second of [param population_type], or of all types if -1,
## smoothed over about a quarter. Safe default on an out-of-range index.
func get_population_birth_rate(_population_type := -1) -> float:
	return 0.0


## Returns the deaths per second of [param population_type], or of all types if -1,
## starvation included, smoothed over about a quarter. Safe default on an out-of-range index.
func get_population_death_rate(_population_type := -1) -> float:
	return 0.0


## Returns the starvation deaths per second of [param population_type], or of all types if
## -1, smoothed over about a quarter: the people who die for want of life support. Safe
## default on an out-of-range index.
func get_population_starvation_rate(_population_type := -1) -> float:
	return 0.0


## Returns the life expectancy at birth of [param population_type] at its present death
## rates, in seconds. NAN at an aggregate with an empty age group, whose death rate is
## unknown. Safe default on an out-of-range index.
func get_population_life_expectancy(_population_type: int) -> float:
	return 0.0


## Returns [param population_type]'s [param knob], an [enum Enums.PopulationKnobs]: a factor of one
## where it lives by its type's rates (POPULATION_MODEL.md, "Demographics", the knobs). A
## facility's own, and at an aggregate its members' averaged over their heads; NAN where none of its
## people are, or without a population. Safe default on an out-of-range index.
func get_population_knob(_population_type: int, _knob: int) -> float:
	return NAN


## Returns the movers who arrived per second at [param population_type], or of all types if -1,
## from elsewhere at their locus, smoothed over about a quarter (POPULATION_MODEL.md, "Migration").
## At an aggregate, its members' movers to one another count too. Safe default on an out-of-range
## index.
func get_population_arrival_rate(_population_type := -1) -> float:
	return 0.0


## Returns the movers who left [param population_type] per second, or of all types if -1, for
## elsewhere at their locus, smoothed over about a quarter (see
## [method get_population_arrival_rate]). Safe default on an out-of-range index.
func get_population_departure_rate(_population_type := -1) -> float:
	return 0.0


## Returns the share of [param population_type]'s want for [param need], a
## [code]needs.tsv[/code] row, that it got (1.0 = fully met), smoothed over about a month for
## an existence need and a quarter for the others, or of all types' if -1. Below its type's
## threshold in any existence need, people starve. Where several types' or facilities' are
## combined, each weighs by what its want costs at the long prices, each local price averaged
## over a decade. 1.0 for a need no one here has a want for. Safe default on an out-of-range
## index.
func get_population_satisfaction(_population_type: int, _need: int) -> float:
	return 1.0


## Returns the share of its want for [param need] that [param decile] of [param population_type]
## got, one of [constant N_DECILES], best off first, smoothed as
## [method get_population_satisfaction] is: how well its worse off are served beside its better
## off. Facility only; 1.0 elsewhere. Safe default on an out-of-range index.
func get_population_decile_satisfaction(_population_type: int, _need: int, _decile: int
		) -> float:
	return 1.0


## Returns what [param population_type]'s wants for [param need] cost a second at the long prices,
## each local price averaged over a decade, or all types' if -1, in dollars: the weight its
## satisfaction carries where several types' or facilities' are combined. 0.0 without a
## population. Safe default on an out-of-range index.
func get_population_want_value(_population_type: int, _need: int) -> float:
	return 0.0


## Returns [param population_type]'s wealth, or all types' if -1, in dollars: all its residents
## hold, the money they spend from and what they have lent the credit market; a facility's deciles
## hold it as unevenly as they are served. 0.0 without a population.
func get_population_wealth(_population_type := -1) -> float:
	return 0.0


## Returns the most of [param population_type]'s able hours it offers, or of all types' if -1:
## its head count in each life stage times its type's work weights and the hours a working
## head works being all of them. NAN where no one is able to work; 0.0 without a population.
func get_population_participation(_population_type := -1) -> float:
	return 0.0


## Returns the share of [param population_type]'s hours that its [param kind] of work takes, its
## kinds those its type's work_resources (populations.tsv) list, in their order: how its people are
## spread over the trades it can work, moving toward those that pay better over years
## (POPULATION_MODEL.md, "Kinds of work, as built"). A facility's own; NAN elsewhere, without a
## population or on an out-of-range index.
func get_population_work_share(_population_type: int, _kind: int) -> float:
	return NAN


## Returns the work an hour of [param population_type] makes at its [param kind] of work, its kinds
## those its type's work_resources (populations.tsv) list, in their order: what its workforce's
## schooling gives at that kind, each kind's returns by level of school its own
## (POPULATION_MODEL.md, "Productivity and schooling"), a made type's at its owner's capability
## there. A facility's own; NAN elsewhere, without a population or on an out-of-range index.
func get_population_work_productivity(_population_type: int, _kind: int) -> float:
	return NAN


## Returns what [param population_type]'s wealth buys, or all types' if -1: the years of its
## wants it would pay for at local prices. The true measure of its wealth, which compares
## across places; 0.0 without a population.
func get_population_years_of_wants(_population_type := -1) -> float:
	return 0.0


## Returns [param population_type]'s inequality, how unevenly its people hold their means, their wealth measured
## in years of their wants, or all types' people if -1: the standard deviation of the log of
## their means, 0.0 if all hold alike. A facility's type holds its own. Where facilities or
## types are combined it is the inequality whose Theil index is
## theirs, which counts how far their means differ as well. NAN where no one's means are known;
## 0.0 without a population.
func get_population_inequality(_population_type := -1) -> float:
	return 0.0


## Returns the hours [param population_type]'s residents could work in their last interval, or
## all types' if -1: their able hours at their participation, less those their people lent as staff
## work elsewhere, of which they offer at the wage those whose time they would rather give up. In
## hours per second, the sim unit of an hour its work resource is counted in: the number able to
## work at once. 0.0 without a population.
func get_population_offered_hours(_population_type := -1) -> float:
	return 0.0


## Returns the hours [param population_type]'s residents worked in their last interval, or
## all types' if -1, as [method get_population_offered_hours]. 0.0 without a population.
func get_population_worked_hours(_population_type := -1) -> float:
	return 0.0


## Returns what [param population_type]'s work was paid in its last interval, or all types'
## if -1, in dollars per hour worked, the sim unit of an hour its work resource is counted in: the
## wage. NAN where no one worked; 0.0 without a population.
func get_population_wage(_population_type := -1) -> float:
	return 0.0


## Returns the work an hour of [param population_type] makes, its productivity, or of all types'
## if -1: 1.0 is the hour its work resources' recipes assume. A facility's type holds its own, at
## its kinds of work at their shares of its hours ([method get_population_work_productivity]);
## elsewhere it is the work its residents' hours made in their last interval over those hours. NAN
## where no one worked or without a population.
func get_population_productivity(_population_type := -1) -> float:
	return NAN


## Returns the schooling [param population_type]'s people hold, in seconds: those of its
## [param age_group], one of the type's eight, an age group that gains schooling counting what its
## people will carry out of it, or with -1 its workforce's, each life stage weighted as its type
## counts it a working head. NAN where no one is, without a population or on an out-of-range
## index.
func get_population_schooling(_population_type: int, _age_group := -1) -> float:
	return NAN


## Returns the schooling a newborn of [param population_type] would gain over its life at the
## learning its young were served in their last interval, in seconds: its expected schooling. NAN
## where none of its people gain schooling now, without a population or on an out-of-range index.
func get_population_expected_schooling(_population_type: int) -> float:
	return NAN


## Returns what [param _population_type]'s residents paid in their last interval for what they
## drew, or all types' if -1, in dollars per second. 0.0 without a population.
func get_population_spending(_population_type := -1) -> float:
	return 0.0


## Returns what [param _population_type]'s residents got from their treasuries in their last
## interval, or all types' if -1, in dollars per second: the government's transfers and the
## corporate dividends, less what either drew from them where it was short (FINANCIAL_MODEL.md,
## "Ownership, as built"). 0.0 without a population.
func get_population_dividends(_population_type := -1) -> float:
	return 0.0


## Returns what [param population_type]'s residents saved in their last interval, or all types' if
## -1, in dollars per second: what they were paid and passed past what they spent, which joins the
## money they hold (FINANCIAL_MODEL.md, "Saving and borrowing"). 0.0 without a population.
func get_population_saving(_population_type := -1) -> float:
	return 0.0


## Returns what the credit market lent of [param population_type]'s residents' money in their last
## interval, or all types' if -1, in dollars per second: none where the interest rate doesn't pay
## what holding their money earns them, and otherwise only what its borrowers drew
## (FINANCIAL_MODEL.md, "A glut of saving"). 0.0 without a population.
func get_population_lending(_population_type := -1) -> float:
	return 0.0


## Returns the price level of [param _population_type]'s wants, or all types' if -1: what a year
## of them costs at local prices over what it would at the long prices, each local price
## averaged over a decade: how far the prices of its wants stand from what they have cost
## lately. NAN where nothing is wanted.
func get_population_price_level(_population_type := -1) -> float:
	return NAN


## Returns the per-quarter population-number history (oldest first) for
## [param population_type], or an empty array. Safe default on an out-of-range
## index.
func get_population_number_history(_population_type: int) -> PackedFloat64Array:
	return PackedFloat64Array()


# Biome data (read-only). Default 0.0; developed proxies override.

## Returns current bioproductivity.
func get_biome_bioproductivity() -> float:
	return 0.0


## Returns current biomass.
func get_biome_biomass() -> float:
	return 0.0


## Returns current biodiversity (minimum 1.0 where a biome is present).
func get_biome_biodiversity() -> float:
	return 0.0


# Cyberspace data (read-only). Default 0.0; developed proxies override.

## Returns the current computation rate.
func get_cyberspace_computation_rate() -> float:
	return 0.0


## Returns current information (minimum 1.0 where cyberspace is present).
func get_cyberspace_information() -> float:
	return 0.0


# ********************************* SELECTION *********************************
# IVSelectionManager's hooks, called on the main thread while this proxy is selected. They read
# only what is fixed once the proxy is ready.

## Returns the [IVBody] of this proxy's locus, which [IVSelectionManager] reports as the body of
## this selection; null if not applicable.
func get_selection_body() -> IVBody:
	var body_name := get_body_name()
	return IVBody.bodies[body_name] if body_name else null


## Returns what the camera goes to for this selection: its locus's body.
func get_selection_camera_target() -> Node3D:
	return get_selection_body()


## Returns the image shown for this selection: its locus's body's.
func get_selection_texture_2d() -> Texture2D:
	var body := get_selection_body()
	return body.texture_2d if body else null


## Returns the selection above this one: the body above its locus's. A facility at a locus with
## other facilities goes to its locus first.
func get_selection_up() -> Object:
	var body := get_selection_body()
	return body.get_selection_up() if body else null


## As [method IVBody.get_selection_down], from its locus's body.
func get_selection_down() -> Object:
	var body := get_selection_body()
	return body.get_selection_down() if body else null


## As [method IVBody.get_selection_next], from its locus's body.
func get_selection_next() -> Object:
	var body := get_selection_body()
	return body.get_selection_next() if body else null


## As [method IVBody.get_selection_last], from its locus's body.
func get_selection_last() -> Object:
	var body := get_selection_body()
	return body.get_selection_last() if body else null


## As [method IVBody.get_selection_next_star], from its locus's body.
func get_selection_next_star() -> Object:
	var body := get_selection_body()
	return body.get_selection_next_star() if body else null


## As [method IVBody.get_selection_last_star], from its locus's body.
func get_selection_last_star() -> Object:
	var body := get_selection_body()
	return body.get_selection_last_star() if body else null


## As [method IVBody.get_selection_next_planet], from its locus's body.
func get_selection_next_planet() -> Object:
	var body := get_selection_body()
	return body.get_selection_next_planet() if body else null


## As [method IVBody.get_selection_last_planet], from its locus's body.
func get_selection_last_planet() -> Object:
	var body := get_selection_body()
	return body.get_selection_last_planet() if body else null


## As [method IVBody.get_selection_next_major_moon], from its locus's body.
func get_selection_next_major_moon() -> Object:
	var body := get_selection_body()
	return body.get_selection_next_major_moon() if body else null


## As [method IVBody.get_selection_last_major_moon], from its locus's body.
func get_selection_last_major_moon() -> Object:
	var body := get_selection_body()
	return body.get_selection_last_major_moon() if body else null


## As [method IVBody.get_selection_next_moon], from its locus's body.
func get_selection_next_moon() -> Object:
	var body := get_selection_body()
	return body.get_selection_next_moon() if body else null


## As [method IVBody.get_selection_last_moon], from its locus's body.
func get_selection_last_moon() -> Object:
	var body := get_selection_body()
	return body.get_selection_last_moon() if body else null


## As [method IVBody.get_selection_next_spacecraft], from its locus's body.
func get_selection_next_spacecraft() -> Object:
	var body := get_selection_body()
	return body.get_selection_next_spacecraft() if body else null


## As [method IVBody.get_selection_last_spacecraft], from its locus's body.
func get_selection_last_spacecraft() -> Object:
	var body := get_selection_body()
	return body.get_selection_last_spacecraft() if body else null
