# facility_base_ai.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name FacilityBaseAI
extends BaseAI

## Default AI for every facility. A human player's facilities run it too, and it sets whatever
## their human leaves on auto (see [Proxy]).
##
## A facility's management (AI_ARCHITECTURE.md, "Who each AI is"). Each interval it decides:[br]
## - its trader's posture, a port's trader its merchant and any other its facility's support;[br]
## - a strategy for each tradable resource, which sets the resource's stock lever and what of it
## the facility may not make or use;[br]
## - at a port, the stock of each resource it holds for its market past its own use, and at what
## price ([constant SPECULATION_TIME]);[br]
## - for what its people couldn't live without, the plant it keeps to spare against the loss of a
## unit of it ([method _author_spare_levers], [constant SPARE_STEP]);[br]
## - the facility's posture, from its player's directive for it, which sets its expansion share, its
## owners' required return and at an agency its research shares, a wind-down taking every module off
## auto and cancelling every buildout;[br]
## - its [member interest_cover];[br]
## - its operations' run policy, from its posture.
##
## To implement a custom facility AI, extend this class and add
## [code]const OVERRIDE_AI := true[/code].[br][br]
##
## Strategy selections are in part declarative. The paired TraderBaseAI trades
## in the posture and resource strategies this AI authors.


## Emitted when [member facility_strategy] changes.
signal facility_strategy_changed(strategy_id: int)
## Emitted when [member trader_strategy] changes.
signal trader_strategy_changed(strategy_id: int)
## Emitted when an entry in [member facility_resource_strategies] changes.
signal facility_resource_strategy_changed(resource_type: int, strategy_id: int)
## Emitted when an entry in [member operation_strategies] changes.
signal operation_strategy_changed(operation_type: int, strategy_id: int)


## Facility-posture strategies.
enum FacilityStrategies {
	## Starting / no-op stance; no special posture.
	NEUTRAL,
	## Pursue expansion of capacity and footprint; accept thinner margins.
	## Analog: scale-up startup, frontier development.
	GROWTH,
	## Optimize ROI on existing capacity; defer expansion. Analog: mature
	## industrial site tuning throughput.
	PROFITABILITY,
	## Spread operations across resources and process groups to reduce
	## concentration risk. Analog: integrated conglomerate.
	DIVERSIFICATION,
	## Focus capacity on the most profitable or strategic operations; let
	## others wither. Analog: hyper-focused supplier (e.g., a single-product
	## foundry).
	SPECIALIZATION,
	## Maintain presence and capability regardless of economics. Analog:
	## forward military base, polar research station.
	STRATEGIC_OUTPOST,
	## Early-stage facility; prioritize learning, training, and capability
	## over current profit. Analog: pilot plant, new colony.
	DEVELOPMENT,
	## Mature operations; replace capacity as it depreciates; resist large
	## swings. Analog: established refinery or mill.
	STEADY_STATE,
	## Orderly wind-down of all operations; preserve safety; do not reinvest.
	## Analog: planned plant closure.
	DECOMMISSIONING,
	## Crisis mode; activate all available capacity; suspend normal economic
	## constraints. Analog: wartime production, disaster response.
	EMERGENCY,
	N_BASE_FACILITY_STRATEGIES,
}

## Per-resource facility strategies — how this facility views a particular
## resource given its own operations, inventory state, and player strategies.
enum FacilityResourceStrategies {
	## No special facility-level stance beyond a quarter horizon of stock, about an
	## interval's use; trader applies its own per-resource strategy independently.
	NEUTRAL,
	## Primary saleable output the facility exists to produce; the operations
	## that produce it carry the facility's revenue thesis. Analog: a copper
	## smelter's cathode copper.
	PRIMARY_PRODUCT,
	## Additional saleable output run only when margins justify; capacity is
	## discretionary. Analog: a refinery's specialty chemicals or asphalt.
	SECONDARY_PRODUCT,
	## Output produced in fixed ratio with another (usually primary) output;
	## cannot be throttled independently — must be sold, stored, or its
	## producing op must idle. Analog: a refinery's LPG alongside gasoline,
	## sulfur from sour-crude refining.
	COPRODUCT,
	## Low-value output of a producing operation; not a profit center, but
	## must move off-site to keep the line running. Analog: scrap metal,
	## slag, spent caustic.
	BYPRODUCT,
	## Non-commodity output that must be disposed of (vented, dumped, stored
	## as overburden); operations are constrained by available disposal
	## capacity. Analog: flare gas, mine tailings, CO2 emissions.
	WASTE,
	## Input without which primary operations halt; supply continuity matters
	## more than per-unit price. Analog: a fab's ultra-pure water and
	## photoresist; a smelter's contracted electricity.
	CRITICAL_INPUT,
	## Operating input with adequate market liquidity and substitutability;
	## buy lean at prevailing prices. Analog: a factory's commodity natural
	## gas or merchant-grade steel.
	ROUTINE_INPUT,
	## Small-quantity consumables, reagents, MRO supplies; cost of doing
	## business with no strategic weight. Analog: lubricants, catalyst
	## makeup, filter media.
	CONSUMABLE,
	## Produced and consumed within the facility's own process loop; external
	## trade is unwanted or impractical. Analog: a chemical complex's hydrogen
	## produced and consumed inside the integrated fenceline; reflux streams.
	CLOSED_LOOP_INTERMEDIATE,
	## Accumulate inventory well beyond operating need; pull supply from the
	## market or run producing ops at strategic-hold rates. Analog: a mill
	## stockpiling a sanction-vulnerable ore.
	STRATEGIC_RESERVE,
	## Inventory is being held or worked as a directional trading position
	## rather than for operational continuity. Analog: a refiner taking a
	## crude position outside normal hedging.
	SPECULATIVE_POSITION,
	## The facility is exiting this resource long-term; wind down ops that
	## produce or consume it and run inventory down. Analog: a multi-product
	## plant exiting a product line; a utility's coal phase-down.
	PHASE_OUT,
	N_BASE_FACILITY_RESOURCE_STRATEGIES,
}

## Per-operation strategies.
enum OperationStrategies {
	## Delegate to server-side automation hints (the [code]FROM_SERVER_MASK[/code]
	## half of operations flags); minimal AI intervention.
	AUTO,
	## Run when gross margin is positive; ramp up in favorable periods; idle
	## when unprofitable. Analog: merchant power plant on the spot market.
	PROFIT_MAXIMIZE,
	## Run at full capacity regardless of margin. Analog: wartime production
	## quota, strategic stockpile build.
	VOLUME_MAXIMIZE,
	## Run continuously at a steady rate; do not chase short-term price
	## signals. Analog: nuclear plants, blast furnaces — expensive to cycle.
	BASELOAD,
	## Idle most of the time; activate only during price spikes or shortages.
	## Analog: gas-peaking power plants.
	PEAKER,
	## Idle but preserve restart capability without decommissioning. Analog:
	## laid-up steel mills, cocooned aircraft.
	MOTHBALL,
	## Wind down toward permanent retirement; do not invest in maintenance.
	## Analog: end-of-life mine, deprecated fab.
	DECOMMISSION,
	## Throttle to match observed local offtake. Analog: load-following power
	## plant.
	DEMAND_FOLLOWING,
	## Ramp up in response to local shortages even at margin loss. Analog:
	## emergency-supply duty, public-utility obligation.
	SHORTAGE_RELIEF,
	## Run regardless of margin to drive down unit costs and accumulate
	## experience. Analog: early-stage industries (early solar, EVs) on the
	## learning curve.
	LEARNING,
	## Extract maximum output while resource quality is high; defer maintenance
	## and reinvestment. Analog: late-stage mining, declining oilfield.
	HARVEST,
	## Maintain a minimum viable run rate for strategic reasons even at a loss.
	## Analog: keeping a domestic semiconductor fab alive for national
	## security.
	STRATEGIC_HOLD,
	## Throttle run rate to match downstream clearance — disposal capacity
	## for waste, storage or offtake for byproducts and coproducts, atmospheric
	## or surface caps. The op is constrained by the slowest output we can
	## move, not by input availability or output margin. Analog: a refinery
	## limited by sulfur-handling capacity; a mine limited by tailings-pond
	## headroom.
	CLEARANCE_LIMITED,
	N_BASE_OPERATION_STRATEGIES,
}


## How long a port expects to hold its speculative stock before its market's price comes back to
## what supplying it costs, over which it carries the stock (PRODUCTION_MODEL.md, "A facility's
## stock of a resource", a port's stock). A year, from recall of how long a commodity's price takes
## to come back to its cost after a shock.
const SPECULATION_HORIZON := IVUnits.YEAR
## How long a resource's speculative stock and the price it is held at take to follow their targets,
## and how long the market's stock's fall that reckons a glut's end is averaged over. A month: slow
## against the interval, so that the levers it moves answer its price and its market over weeks,
## never the interval's.
const SPECULATION_TIME := 30.0 * IVUnits.DAY
## How far what the facility could lose of a resource, a share of its use, must move from what it
## keeps plant to spare for before it keeps for that instead. A tenth: less is what a facility's use
## and its units' making stray from month to month.
const SPARE_STEP := 0.1

## Short alias for the per-resource strategy enum, used by the authoring helpers.
const _RS := FacilityResourceStrategies


## Member names persisted by save/load (interval timing inherited from BaseAI).
const PERSIST_PROPERTIES: Array[StringName] = [
	&"_last_interval",
	&"_next_interval",
	&"facility_strategy",
	&"trader_strategy",
	&"facility_resource_strategies",
	&"operation_strategies",
	&"_speculative_stocks",
	&"_speculative_prices",
	&"_glut_ends",
	&"_market_falls",
	&"_last_market_stocks",
	&"_reading_times",
	&"_from_surveys",
]


## Facility-posture strategy definitions; index = [enum FacilityStrategies] value.
## The [code]expansion_share[/code] key (read by [method _apply_facility_knobs]) is the share of
## what the facility's budget leaves past its committed lines, its replacement of what wears out
## among them, that its owners leave in it for expansion ([member FacilityProxy.expansion_share];
## FINANCIAL_MODEL.md, "Budgets"), which the server holds below one; an omitted key (NAN) holds.
## The [code]funds_research[/code] key has an agency's facility spend all expansion's share leaves
## of the same on its programs, since it pays nothing out: observing by its agency's
## [member PlayerBaseAI.observing_share] and research, by its allocation, with the rest, each shared
## among its resources (see [method FacilityProxy.set_inventory_research_share]); a nation's
## facility's research is its operations' business research and its polity's public research
## (TECHNOLOGY_MODEL.md, "Research"), which no share sets. An omitted key spends none. The
## [code]required_return[/code] key is what the posture's owners require of their money, a year
## ([member FacilityProxy.required_return]); an omitted key takes [member required_return]. The
## DECOMMISSIONING posture expands nothing and winds the facility down ([method _wind_down]).
## Postures never selected by [method _reconcile_facility_strategy] are left empty.
static var facility_strategy_defs: Array[Dictionary] = [
	{}, # NEUTRAL
	{&"expansion_share": 0.25, &"funds_research": true}, # GROWTH
	{&"expansion_share": 0.13, &"funds_research": true, &"required_return": 0.04}, # PROFITABILITY
	{}, # DIVERSIFICATION
	{}, # SPECIALIZATION
	{&"expansion_share": 0.05, &"funds_research": true,
			&"required_return": 0.0}, # STRATEGIC_OUTPOST
	{}, # DEVELOPMENT
	{&"expansion_share": 0.08, &"funds_research": true, &"required_return": 0.03}, # STEADY_STATE
	{&"expansion_share": 0.0}, # DECOMMISSIONING
	{}, # EMERGENCY
]

## Per-resource facility-level strategy definitions; index =
## [enum FacilityResourceStrategies] value. Keys are facility-side knob params
## read by [method _apply_strategy_knobs]: [code]level_lever[/code] (stock held beyond
## the critical level, in time horizons of use; see
## [method FacilityProxy.set_inventory_level_lever]), [code]import_horizons[/code] (a reserve, in
## time horizons of what the facility uses past what its plant makes, held where that is more than
## the level lever; FINANCIAL_MODEL.md, "A government cut off"), [code]prohibit_production[/code],
## [code]prohibit_consumption[/code], and [code]speculates[/code], false where the resource keeps no
## speculative stock ([method _update_speculative_stocks]). Empty entries take all defaults (nothing
## beyond the critical level, no reserve, no flags, a speculative stock at a port).
static var facility_resource_strategy_defs: Array[Dictionary] = [
	{&"level_lever": 0.25}, # NEUTRAL
	{}, # PRIMARY_PRODUCT
	{}, # SECONDARY_PRODUCT
	{}, # COPRODUCT
	{}, # BYPRODUCT
	{}, # WASTE
	{&"level_lever": 1.0}, # CRITICAL_INPUT
	{}, # ROUTINE_INPUT
	{}, # CONSUMABLE
	{}, # CLOSED_LOOP_INTERMEDIATE
	{&"level_lever": 0.25, &"import_horizons": 3.0}, # STRATEGIC_RESERVE
	{}, # SPECULATIVE_POSITION
	{&"prohibit_production": true, &"speculates": false}, # PHASE_OUT
]

## Per-operation strategy definitions; index = [enum OperationStrategies] value.
## The one key, [code]clearance_limited[/code], is the gate switch read by
## [method _apply_operation_knobs]. Empty entries take no gate (AUTO). Every other entry
## is AUTO-equivalent for now: the margin floor that every operation has, 0.0 by default,
## gates it by what it earns, and the server sets each run rate. A strategy that
## runs at a loss, or idles, would set the floor below zero, or past what the
## operation earns ([method FacilityProxy.set_operations_target_margin]).
static var operation_strategy_defs: Array[Dictionary] = [
	{}, # AUTO — full target, server reactive gating only
	{}, # PROFIT_MAXIMIZE — the margin floor that every operation has
	{}, # VOLUME_MAXIMIZE — run full regardless of margin
	{}, # BASELOAD — steady rate (tuning TBD)
	{}, # PEAKER — idle until spike (tuning TBD)
	{}, # MOTHBALL — idle, capacity preserved
	{}, # DECOMMISSION — capacity winds down by the facility's posture; run as AUTO here
	{}, # DEMAND_FOLLOWING — no rule: local prices hold every run to use
	{}, # SHORTAGE_RELIEF
	{}, # LEARNING — run regardless to accumulate experience
	{}, # HARVEST — run for max output
	{}, # STRATEGIC_HOLD
	{&"clearance_limited": true}, # CLEARANCE_LIMITED
]

## The owners' required return under a posture whose def names none: what they require of their
## money, a year, lent or built (see [member FacilityProxy.required_return]). Two percent, a seed of
## the owners' policy, a management's hurdle that stands above the interest rate as a firm's does
## its cost of capital; an AI that builds for more than its return asks less, and one that holds out
## for its margins more (FINANCIAL_MODEL.md, "Risk").
static var required_return := 0.02
## The facility's interest cover: how many times over what carried its debt through the cycle must
## cover a year's interest on what it owes before its builds borrow nothing more (see
## [member FacilityProxy.interest_cover]). Twelve, between what borrowers graded A and AA hold on
## Earth: all a facility owes is repriced as the interest rate moves, so its cover is its room for a
## dearer rate. An AI that borrows nearer to where its lenders would write its debt down sets less,
## and one that builds on its own income more (FINANCIAL_MODEL.md, "Risk", a borrower's default).
static var interest_cover := 12.0
## How long a span of its outgoings, what it pays out for its work and its purchases, the facility
## keeps as cash against paying them before its income comes in (see
## [member FacilityProxy.cash_reserve]). Thirty days, from recall of the month or so of outgoings a
## firm holds in cash; an AI that runs leaner keeps less.
static var cash_reserve_span := 30.0 * IVUnits.DAY
## How far past the least its users keep, in time horizons, a market's cover of a resource, its
## stock over its use, must stand while its stock falls for the facility to read a glut in it, at
## whose end a port expects its price back at what bringing laid-up plant back costs
## ([method _get_speculative_price]). One, a month or so of their use past their usual cover; an AI
## that reads a glut less readily sets more.
static var glut_horizons := 1.0

static var _table_n_rows := IVTableData.table_n_rows
static var _tradable_resources: PackedInt32Array
static var _research_resources: PackedInt32Array # research in resources.tsv
static var _program_resources: PackedInt32Array # those and observing, what an agency's programs buy
static var _resource_storage_classes: PackedInt32Array # -1 for none
static var _resource_decays: PackedFloat64Array # its storage class's, a share a second
static var _existence_resources: Array[PackedInt32Array] # per population type, what it can't go without
static var _resource_makers: Array[PackedInt32Array] # the operations that make each, driven or not
static var _resource_maker_rates: Array[PackedFloat64Array] # what a unit run of each makes of it
static var _operation_inputs: Array[PackedInt32Array] # what each operation draws, driven or not
static var _operation_plant_sizes: PackedFloat64Array # the units of its module lost at once; 0.0 none
static var _class_spaces: PackedInt32Array # each storage class's space resource; -1 for none

var proxy: FacilityProxy


# *****************************************************************************
# persisted

## Facility-posture strategy. See [enum FacilityStrategies].
var facility_strategy := 0
## The posture this facility's paired trader trades in, folded from the facility's
## role. See [enum TraderBaseAI.TraderStrategies].
var trader_strategy := 0
## Per-resource facility-level strategies. See [enum FacilityResourceStrategies].
var facility_resource_strategies: PackedInt32Array
## Per-operation strategies. See [enum OperationStrategies].
var operation_strategies: PackedInt32Array

# *****************************************************************************
# persisted

var _speculative_stocks: PackedFloat64Array # what each is held of for its market, as it follows
var _speculative_prices: PackedFloat64Array # the local price it is held at, as it follows; 0.0 none
var _glut_ends: PackedFloat64Array # time to a glut's reckoned end; NAN none seen, INF none foreseen
var _market_falls: PackedFloat64Array # its market's stock's fall a second while in glut, averaged
var _last_market_stocks: PackedFloat64Array # its market's stock at its last reading
var _reading_times: PackedFloat64Array # when its market was last read; NAN: never
var _from_surveys: PackedByteArray # 1: its market was last read from its locus's survey

# *****************************************************************************

var _player_ai: PlayerBaseAI


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _init() -> void:
	super()
	var n_resources: int = _table_n_rows[&"resources"]
	facility_resource_strategies.resize(n_resources)
	var n_operations: int = _table_n_rows[&"operations"]
	operation_strategies.resize(n_operations)
	_speculative_stocks.resize(n_resources)
	_speculative_prices.resize(n_resources)
	_glut_ends.resize(n_resources)
	_glut_ends.fill(NAN)
	_market_falls.resize(n_resources)
	_last_market_stocks.resize(n_resources)
	_reading_times.resize(n_resources)
	_reading_times.fill(NAN)
	_from_surveys.resize(n_resources)
	if !_tradable_resources:
		var trade_classes: PackedInt64Array = IVTableData.db_tables[&"resources"][&"trade_class"]
		var researches: PackedByteArray = IVTableData.db_tables[&"resources"][&"research"]
		var observings: PackedByteArray = IVTableData.db_tables[&"resources"][&"observing"]
		var storage_classes: PackedInt32Array = IVTableData.db_tables[&"resources"][&"storage_class"]
		var class_decays: PackedFloat32Array = IVTableData.db_tables[&"storage_classes"][&"decay"]
		_class_spaces = IVTableData.db_tables[&"storage_classes"][&"space"]
		_resource_storage_classes.resize(n_resources)
		_resource_decays.resize(n_resources)
		for resource_type in n_resources:
			if trade_classes[resource_type] != -1:
				_tradable_resources.append(resource_type)
			if researches[resource_type]:
				_research_resources.append(resource_type)
			if researches[resource_type] or observings[resource_type]:
				_program_resources.append(resource_type)
			var storage_class := storage_classes[resource_type]
			_resource_storage_classes[resource_type] = storage_class
			if storage_class != -1:
				_resource_decays[resource_type] = class_decays[storage_class]
		_index_makers()


func _clear_for_destruction() -> void:
	proxy = null
	_player_ai = null


func bind_proxy(proxy_: Proxy) -> void:
	proxy = proxy_ as FacilityProxy


func ai_init() -> void:
	_player_ai = Proxy.proxy_bus.player_ais[proxy.player.player_id]
	assert(_player_ai, "FacilityBaseAI expects player's AI to be PlayerBaseAI")
	_player_ai.global_strategy_changed.connect(_on_player_global_strategy_changed)
	_player_ai.player_resource_strategy_changed.connect(_on_player_resource_strategy_changed)
	_player_ai.player_facility_strategy_changed.connect(_on_player_facility_strategy_changed)
	_player_ai.locus_strategy_changed.connect(_on_player_locus_strategy_changed)
	_author_strategies()


## Authors every strategy again, so that a change of the capability, directive or stock one is read
## from reaches it within an interval; a strategy's signal fires only on its change.
func process_ai_interval(delta: float) -> void:
	_update_speculative_stocks(delta)
	_author_strategies()
	_author_spare_levers()


# **************************** STRATEGY LISTENERS *****************************

func _on_player_global_strategy_changed(_strategy_id: int) -> void:
	_author_resource_strategies()


func _on_player_resource_strategy_changed(_resource_type: int, _strategy_id: int) -> void:
	_author_resource_strategies()


func _on_player_facility_strategy_changed(facility_id: int, _strategy_id: int) -> void:
	if facility_id == proxy.facility_id:
		_author_strategies()


func _on_player_locus_strategy_changed(_target_locus_id: int, _strategy_id: int) -> void:
	pass # locus strategies are not folded into per-resource policy in the base AI


# **************************** INTERNAL PRIVATE *******************************

## Authors the trader's posture, then every resource's, the facility's and every operation's
## strategy, and applies their server knobs: the one pass at init, after a load, each interval and
## on a change of the player's directive for this facility. The trader's posture goes first: the
## resource knobs read whether the facility is a port's from it.
func _author_strategies() -> void:
	_author_trader_strategy()
	_author_resource_strategies()
	_author_facility_strategy()
	_author_operation_strategies()


## Sets [member facility_resource_strategies] for [param resource_type],
## emitting [signal facility_resource_strategy_changed] only on change.
func _set_facility_resource_strategy(resource_type: int, strategy_id: int) -> void:
	if facility_resource_strategies[resource_type] == strategy_id:
		return
	facility_resource_strategies[resource_type] = strategy_id
	facility_resource_strategy_changed.emit(resource_type, strategy_id)


## Authors sticky per-resource policy for every tradable resource and applies the
## resulting server knobs. Run by [method _author_strategies], and on a change of the
## player's global or resource directives.
func _author_resource_strategies() -> void:
	for resource_type in _tradable_resources:
		var capability := _capability_strategy(resource_type)
		var strategy := _reconcile_resource_strategy(resource_type, capability)
		_set_facility_resource_strategy(resource_type, strategy)
		_apply_strategy_knobs(resource_type, strategy)


## Sticky producer/consumer identity from server capability bits, never from rate.
## Returns NEUTRAL until the server has published capability for this resource.
func _capability_strategy(resource_type: int) -> int:
	const TRADABLE := FacilityProxy.InventoryFlags.TRADABLE
	const CAN_HAVE_INPUT := FacilityProxy.InventoryFlags.CAN_HAVE_INPUT
	const CAN_HAVE_OUTPUT := FacilityProxy.InventoryFlags.CAN_HAVE_OUTPUT
	var flags := proxy.get_inventory_flags(resource_type)
	if !(flags & TRADABLE):
		return _RS.NEUTRAL
	var can_produce := bool(flags & CAN_HAVE_OUTPUT)
	var can_consume := bool(flags & CAN_HAVE_INPUT)
	if !can_produce and !can_consume:
		return _RS.NEUTRAL
	if can_produce and can_consume:
		# Produced and consumed here, where nothing but a stock covers an interval's gap between
		# what is made and what is drawn (PRODUCTION_MODEL.md, "A facility's stock of a resource").
		return _RS.NEUTRAL
	if can_produce:
		return _RS.PRIMARY_PRODUCT
	return _RS.CRITICAL_INPUT


## Folds own crisis and player influence onto the capability identity by fixed
## precedence: own crisis > player structural directive > player influence >
## capability default. Own crisis is per resource: a resource the facility uses more of
## than it makes, whose stock falls below its critical level, escalates to CRITICAL_INPUT,
## and stays there until its stock refills the desired level that sets. One it makes more of
## than it uses is never in crisis: its stock runs low because it sells. A crisis is read from
## what the market brings, so none escalates where [member BaseAI.held_at_seeds]. A custom AI
## overrides this to change reconciliation.
func _reconcile_resource_strategy(resource_type: int, capability: int) -> int:
	const CAN_HAVE_INPUT := FacilityProxy.InventoryFlags.CAN_HAVE_INPUT
	const OPS_RESERVE_BREACHED := FacilityProxy.InventoryFlags.OPS_RESERVE_BREACHED
	const STRATEGIC_RESERVE_BREACHED := FacilityProxy.InventoryFlags.STRATEGIC_RESERVE_BREACHED
	const PR := PlayerBaseAI.PlayerResourceStrategies
	const PF := PlayerBaseAI.PlayerFacilityStrategies

	# (1) Own crisis: a resource used here beyond what is made here, in shortage, prioritizes
	# supply continuity.
	var inv_flags := proxy.get_inventory_flags(resource_type)
	if (!held_at_seeds and inv_flags & CAN_HAVE_INPUT
			and proxy.get_inventory_expected_rate(resource_type) < 0.0):
		if inv_flags & OPS_RESERVE_BREACHED:
			return _RS.CRITICAL_INPUT
		# Hold until the desired level refills, or the escalation ends the interval stock
		# crosses the critical level. Only an escalated resource holds: stock short of a
		# stockpile directive's larger level is not a shortage.
		if (facility_resource_strategies[resource_type] == _RS.CRITICAL_INPUT
				and inv_flags & STRATEGIC_RESERVE_BREACHED):
			return _RS.CRITICAL_INPUT

	# (2) Player structural directive overrides influence and capability.
	if _player_ai.player_facility_strategies.get(proxy.facility_id, 0) == PF.DIVEST:
		return _RS.PHASE_OUT
	var player_resource := _player_ai.player_resource_strategies[resource_type]
	if player_resource == PR.DIVEST or player_resource == PR.EMBARGO:
		return _RS.PHASE_OUT

	# (3) Player influence: stockpile / lock-in supply accumulates a reserve.
	if player_resource == PR.STRATEGIC_STOCKPILE or player_resource == PR.DOMINATE_DEMAND:
		return _RS.STRATEGIC_RESERVE

	# (4) Capability default.
	return capability


## Translates the resource's strategy def into server knobs: the level lever, a port's speculative
## stock and its price except where [member BaseAI.held_at_seeds] or the def keeps none, and the
## PROHIBIT inventory flag bits (flags written only on change; preserves any other FROM_PROXY
## bits).
func _apply_strategy_knobs(resource_type: int, strategy: int) -> void:
	const PROHIBIT_CONSUMPTION := FacilityProxy.InventoryFlags.PROHIBIT_CONSUMPTION
	const PROHIBIT_PRODUCTION := FacilityProxy.InventoryFlags.PROHIBIT_PRODUCTION
	const FROM_PROXY_MASK := FacilityProxy.InventoryFlags.FROM_PROXY_MASK
	const EMBARGO := PlayerBaseAI.PlayerResourceStrategies.EMBARGO
	var def := facility_resource_strategy_defs[strategy]

	proxy.set_inventory_level_lever(resource_type, _get_usual_lever(resource_type, strategy))
	var speculative_stock := 0.0
	var speculative_price := 0.0
	if !held_at_seeds and def.get(&"speculates", true):
		speculative_stock = _speculative_stocks[resource_type]
		if speculative_stock > 0.0:
			speculative_price = _speculative_prices[resource_type]
	proxy.set_inventory_speculative_stock(resource_type, speculative_stock, speculative_price)

	var current := proxy.get_inventory_flags(resource_type) & FROM_PROXY_MASK
	var desired := current & ~(PROHIBIT_CONSUMPTION | PROHIBIT_PRODUCTION)
	if def.get(&"prohibit_production", false):
		desired |= PROHIBIT_PRODUCTION
	if def.get(&"prohibit_consumption", false):
		desired |= PROHIBIT_CONSUMPTION
	if strategy == _RS.PHASE_OUT \
			and _player_ai.player_resource_strategies[resource_type] == EMBARGO:
		desired |= PROHIBIT_CONSUMPTION
	if desired != current:
		proxy.set_inventory_flags(resource_type, desired)


## Sets [member facility_strategy], emitting [signal facility_strategy_changed]
## only on change.
func _set_facility_strategy(strategy_id: int) -> void:
	if facility_strategy == strategy_id:
		return
	facility_strategy = strategy_id
	facility_strategy_changed.emit(strategy_id)


## Authors the facility-wide posture and applies its server buildout knobs — the
## facility analog of [method _author_resource_strategies], run by
## [method _author_strategies]. What each module builds is the server's planner's job, not the
## AI's, but in a wind-down ([method _wind_down]).
func _author_facility_strategy() -> void:
	var was_winding_down := facility_strategy == FacilityStrategies.DECOMMISSIONING
	var strategy := _reconcile_facility_strategy()
	_set_facility_strategy(strategy)
	_apply_facility_knobs(strategy)
	var is_winding_down := strategy == FacilityStrategies.DECOMMISSIONING
	if is_winding_down != was_winding_down:
		_wind_down(is_winding_down)


## Where [param is_winding_down], takes every module off auto and cancels every buildout, so that
## the facility replaces nothing and its plant wears away as it runs; where not, puts every module
## back on auto. A custom AI that would take plant down sooner orders teardowns
## ([method FacilityProxy.order_operations_teardown]).
func _wind_down(is_winding_down: bool) -> void:
	const HOLD_CANCEL := FacilityProxy.BuildoutHolds.HOLD_CANCEL
	var n_modules: int = IVTableData.table_n_rows[&"modules"]
	for module_type in n_modules:
		proxy.set_operations_module_auto(module_type, !is_winding_down)
	if !is_winding_down:
		return
	for buildout in proxy.get_operations_buildouts():
		var id: int = buildout[&"id"]
		proxy.hold_operations_buildout(id, HOLD_CANCEL)


## Folds the player's per-facility directive into a facility posture. Contraction
## (the DECOMMISSIONING posture) is reserved for an explicit wind-down directive;
## every other directive grows or holds, leaving the facility to grow autonomously
## with no directive. A custom AI overrides this to change the mapping or to weigh
## the facility's own situation.
func _reconcile_facility_strategy() -> int:
	const PF := PlayerBaseAI.PlayerFacilityStrategies
	const FS := FacilityStrategies
	var directive: int = _player_ai.player_facility_strategies.get(proxy.facility_id, 0)
	match directive:
		PF.DIVEST:
			return FS.DECOMMISSIONING
		PF.FLAGSHIP, PF.STAR:
			return FS.GROWTH
		PF.CASH_COW, PF.QUESTION_MARK, PF.DOG:
			return FS.PROFITABILITY
		PF.STRATEGIC_OUTPOST:
			return FS.STRATEGIC_OUTPOST
		PF.SUBSIDIZED:
			return FS.STEADY_STATE
	return FS.GROWTH # NEUTRAL and any add-on directive: autonomous growth


## Applies the posture's def: the facility's expansion share, its research shares, its owners'
## required return, its [member interest_cover] and the cash it keeps, [member cash_reserve_span] of
## its outgoings once it has a budget. Leaves a share its human holds alone, the others filling what
## it leaves (FINANCIAL_MODEL.md, "Budgets").
func _apply_facility_knobs(strategy: int) -> void:
	var def := facility_strategy_defs[strategy]
	var owners_return: float = def.get(&"required_return", required_return)
	proxy.set_required_return(owners_return)
	proxy.set_interest_cover(interest_cover)
	var outgoings := proxy.get_budget_line(FacilityProxy.BudgetLines.BUDGET_OUTGOINGS)
	if !is_nan(outgoings):
		proxy.set_cash_reserve(maxf(outgoings, 0.0) * cash_reserve_span / IVUnits.YEAR)
	var expansion_share: float = def.get(&"expansion_share", NAN)
	var is_agency := proxy.get_player_class() == Enums.PlayerClasses.PLAYER_CLASS_AGENCY
	var research_share := 0.0
	if is_agency and def.get(&"funds_research", false):
		research_share = 1.0 - expansion_share if expansion_share > 0.0 else 1.0
	var program_resources := _program_resources
	if expansion_share >= 0.0 and !program_resources.is_empty():
		var held_shares := PackedFloat64Array([NAN, NAN])
		if proxy.is_expansion_share_held():
			held_shares[0] = proxy.held_expansion_share
		for resource_type in program_resources:
			if proxy.is_inventory_research_share_held(resource_type):
				held_shares[1] = (0.0 if is_nan(held_shares[1]) else held_shares[1]) + maxf(
						proxy.get_inventory_research_share(resource_type), 0.0)
		if !is_nan(held_shares[0]) or !is_nan(held_shares[1]):
			var shares := Utils.get_filled_budget_shares(
					PackedFloat64Array([expansion_share, research_share]), held_shares, !is_agency)
			expansion_share = shares[0]
			research_share = shares[1]
	if expansion_share >= 0.0:
		proxy.set_expansion_share(expansion_share)
	var observing_share := _player_ai.get_observing_share() if is_agency else 0.0
	var n_research := _research_resources.size()
	var n_observing := program_resources.size() - n_research
	for resource_type in program_resources:
		var share := ((1.0 - observing_share) / n_research if _research_resources.has(resource_type)
				else observing_share / n_observing)
		proxy.set_inventory_research_share(resource_type, research_share * share)


## Sets [member trader_strategy], emitting [signal trader_strategy_changed] only on
## change.
func _set_trader_strategy(strategy_id: int) -> void:
	if trader_strategy == strategy_id:
		return
	trader_strategy = strategy_id
	trader_strategy_changed.emit(strategy_id)


## Authors the posture the paired trader trades in — the trader analog of
## [method _author_facility_strategy], run by [method _author_strategies] before the
## resource strategies, whose knobs depend on it.
func _author_trader_strategy() -> void:
	_set_trader_strategy(_reconcile_trader_strategy())


## Folds the facility's role into its trader's posture: a port's trader is its merchant, and
## any other supplies its facility. A custom AI overrides
## this to weigh a player's directive or the facility's own situation.
func _reconcile_trader_strategy() -> int:
	const TS := TraderBaseAI.TraderStrategies
	return TS.MERCHANT if proxy.port else TS.FACILITY_SUPPORT


## Returns what the facility uses of [param resource_type] past what its plant in service makes at
## full run, a share of its use: what it must bring in. Nothing where it uses none.
func _get_import_share(resource_type: int) -> float:
	var use := proxy.get_inventory_use(resource_type)
	if !(use > 0.0):
		return 0.0
	return clampf(1.0 - proxy.get_inventory_production_capacity(resource_type) / use, 0.0, 1.0)


## True if the trader's posture keeps lots standing on [param resource_type] here, for which a
## port holds a speculative stock.
func _is_port_resource(resource_type: int) -> bool:
	var posture_def := TraderBaseAI.trader_strategy_defs[trader_strategy]
	if !posture_def.get(&"two_sided", false):
		return false
	return TraderBaseAI.is_market_resource(proxy.get_inventory_flags(resource_type))


## Returns the stock lever [param resource_type]'s [param strategy] asks: its def's, or its reserve
## of what the facility imports where that is more.
func _get_usual_lever(resource_type: int, strategy: int) -> float:
	var def := facility_resource_strategy_defs[strategy]
	var lever: float = def.get(&"level_lever", 0.0)
	var import_horizons: float = def.get(&"import_horizons", 0.0)
	if import_horizons > 0.0:
		lever = maxf(lever, import_horizons * _get_import_share(resource_type))
	return lever


## Moves each tradable resource's speculative stock and the local price it is held at over [param
## delta] toward their targets ([constant SPECULATION_TIME]), sized by what its market's others
## deliver, never by its own trades, which would feed its buying back into its size
## (PRODUCTION_MODEL.md, "A port's speculative stock"). None anywhere but a port, nor before
## its locus's first survey, nor where [member BaseAI.held_at_seeds].
func _update_speculative_stocks(delta: float) -> void:
	if held_at_seeds or !(delta > 0.0):
		return
	var locus := proxy.locus
	if !locus or locus.get_survey_time() == -INF:
		return
	var weight := 1.0 - exp(-delta / SPECULATION_TIME)
	var owners_return := proxy.required_return / IVUnits.YEAR
	var horizon := proxy.time_horizon
	var market := proxy.market
	var player_id := proxy.player.player_id
	for resource_type in _tradable_resources:
		var glut_end := _read_glut(resource_type, delta)
		if glut_end < 0.0:
			_glut_ends[resource_type] = NAN # past its reckoned end, let go
			glut_end = NAN
		var price := _get_speculative_price(resource_type, glut_end, owners_return)
		var target := 0.0
		if price > 0.0 and horizon > 0.0 and market and _is_port_resource(resource_type):
			var others := (market.get_delivered_volume(resource_type, player_id)
					- proxy.get_operations_bought_rate(resource_type)
					- proxy.get_operations_sold_rate(resource_type))
			target = maxf(others, 0.0) * horizon
		var stock := _speculative_stocks[resource_type]
		_speculative_stocks[resource_type] = stock + (target - stock) * weight
		if !(price > 0.0):
			continue
		var held := _speculative_prices[resource_type]
		# In the log, as a price is remembered.
		_speculative_prices[resource_type] = (exp(lerpf(log(held), log(price), weight))
				if held > 0.0 else price)


## Returns the local price at which the facility would hold half its speculative stock of [param
## resource_type]: what it expects a unit to fetch here when it sells, less its full carry until
## then at [param owners_return], a share a second. [param glut_end] is when the glut its market
## shows ends, from now ([method _read_glut]). 0.0 where it expects nothing: where the survey
## withholds its cost of supply and no glut's end is foreseen, and where keeping it would cost more
## than it fetches.
func _get_speculative_price(resource_type: int, glut_end: float, owners_return: float) -> float:
	var supply_cost := proxy.locus.get_survey_supply_cost(resource_type)
	var expected := supply_cost - proxy.get_inventory_leg(resource_type)
	var time := SPECULATION_HORIZON
	if glut_end >= 0.0 and is_finite(glut_end) and _is_return_needed(resource_type):
		# Its own laid-up plant may be the dearest of its market's to bring back, and no market waits
		# for plant dearer than what its makers would build.
		expected = proxy.get_inventory_return_cost(resource_type)
		if supply_cost < expected: # false where the survey withholds it
			expected = supply_cost
		time = glut_end
	if !(expected > 0.0) or !is_finite(expected):
		return 0.0
	var kept := (expected * exp(-(_resource_decays[resource_type] + owners_return) * time)
			- _get_space_cost(resource_type) * time)
	return kept if kept > 0.0 else 0.0


## Returns what keeping a unit of [param resource_type] for a second costs in its class's space, at
## the more of its storage rent now and what a new store's space would cost: a speculative stock
## held past the room its class has now is held in new space. 0.0 where its class has no space of
## its own, and where its space has no price.
func _get_space_cost(resource_type: int) -> float:
	var storage_class := _resource_storage_classes[resource_type]
	if storage_class == -1:
		return 0.0
	var space_cost := proxy.get_inventory_storage_rent(storage_class)
	if !(space_cost > 0.0) or !is_finite(space_cost):
		space_cost = 0.0
	var space := _class_spaces[storage_class]
	if space == -1:
		return space_cost
	var new_space_cost := proxy.get_inventory_long_run_marginal_cost(space)
	if new_space_cost > space_cost and is_finite(new_space_cost):
		space_cost = new_space_cost
	return space_cost


## Returns the time from now to the end of the glut of [param resource_type] its market shows,
## counted down over [param delta]: NAN where it shows none, INF where its end isn't foreseen. It
## reads its market from its locus's survey as each one lands (PRODUCTION_MODEL.md, "The survey"),
## or where the survey withholds it, from the facility's own figures each interval. A glut is a
## stock past what its users keep by [member glut_horizons] time horizons of its use.
func _read_glut(resource_type: int, delta: float) -> float:
	var glut_end := _glut_ends[resource_type] - delta
	_glut_ends[resource_type] = glut_end
	var is_surveyed := _is_surveyed(resource_type)
	var time := _last_interval
	var own_use := proxy.get_inventory_use(resource_type)
	var stock := proxy.get_inventory_stock(resource_type)
	var use := own_use
	if is_surveyed:
		var locus := proxy.locus
		time = locus.get_survey_time()
		stock = locus.get_survey_stock(resource_type)
		use = locus.get_survey_use(resource_type)
	var last_time := _reading_times[resource_type]
	if is_surveyed != (_from_surveys[resource_type] == 1):
		_from_surveys[resource_type] = 1 if is_surveyed else 0
		last_time = NAN
		_market_falls[resource_type] = 0.0
		glut_end = NAN
		_glut_ends[resource_type] = NAN
	elif !is_nan(last_time) and !(time > last_time):
		return glut_end
	_reading_times[resource_type] = time
	var last := _last_market_stocks[resource_type]
	_last_market_stocks[resource_type] = stock
	var horizon := proxy.time_horizon
	if is_nan(last_time) or !(use > 0.0) or !(own_use > 0.0) or !(horizon > 0.0):
		return glut_end
	var least := proxy.get_inventory_critical_level(resource_type) / own_use * use
	if !(stock > least):
		return glut_end
	var since := time - last_time
	var fall := _market_falls[resource_type]
	fall += ((last - stock) / since - fall) * (1.0 - exp(-since / SPECULATION_TIME))
	_market_falls[resource_type] = fall
	# A survey's figures are as old as the survey: its end is reckoned from when it was taken.
	var age := _last_interval - time
	if is_nan(glut_end):
		if fall > 0.0 and stock - least > glut_horizons * use * horizon:
			glut_end = (stock - least) / fall - age
	else:
		glut_end = (stock - least) / fall - age if fall > 0.0 else INF
	_glut_ends[resource_type] = glut_end
	return glut_end


## Whether the end of a glut of [param resource_type] would need laid-up plant back: some of its
## plant could come back, at a cost past its price now, and its market's plant in service couldn't
## meet its use at full run, read as [method _read_glut] reads its market.
func _is_return_needed(resource_type: int) -> bool:
	var return_cost := proxy.get_inventory_return_cost(resource_type)
	var price := proxy.get_inventory_local_price(resource_type)
	if !(price > 0.0) or !(return_cost > price) or !is_finite(return_cost):
		return false
	if _is_surveyed(resource_type):
		return (proxy.locus.get_survey_production_capacity(resource_type)
				< proxy.locus.get_survey_use(resource_type))
	return (proxy.get_inventory_production_capacity(resource_type)
			< proxy.get_inventory_use(resource_type))


## Whether its locus's survey gives [param resource_type]'s figures, which it withholds where few
## facilities there deal in it, and before its first.
func _is_surveyed(resource_type: int) -> bool:
	var locus := proxy.locus
	return locus != null and !is_nan(locus.get_survey_stock(resource_type))


## Sets how much plant the facility keeps to spare for each resource its people couldn't live
## without, or that what makes one here draws ([method FacilityProxy.set_inventory_spare_lever]):
## what the largest single unit of plant here makes of its use, as far as its market couldn't make
## the loss good before its stock ran out (PRODUCTION_MODEL.md, "Capacity: build what can run",
## plant kept to spare). None for any other, nor where [member BaseAI.held_at_seeds]. It moves one
## only by steps ([constant SPARE_STEP]), and the plant's next review takes it up. A custom AI
## overrides [method _get_spare_lever] to foresee other losses.
func _author_spare_levers() -> void:
	var needed := _get_needed_resources()
	for resource_type in needed.size():
		var lever := 0.0
		if needed[resource_type] == 1 and !held_at_seeds:
			lever = _get_spare_lever(resource_type)
		var last := proxy.get_inventory_spare_lever(resource_type)
		if absf(lever - last) > SPARE_STEP or (lever == 0.0 and last > 0.0):
			proxy.set_inventory_spare_lever(resource_type, lever)


## Returns, by resource, 1 for what the people here can't go without (needs.tsv, its existence tier)
## and for what the operations here that make one draw, and what makes those.
func _get_needed_resources() -> PackedByteArray:
	var needed := PackedByteArray()
	needed.resize(_table_n_rows[&"resources"])
	var found: Array[int] = []
	for population_type in _existence_resources.size():
		if !(proxy.get_population_number(population_type) > 0.0):
			continue
		for resource_type in _existence_resources[population_type]:
			if needed[resource_type] == 0:
				needed[resource_type] = 1
				found.append(resource_type)
	while !found.is_empty():
		var made: int = found.pop_back()
		for operation_type in _resource_makers[made]:
			if !(proxy.get_operations_run_rate(operation_type) > 0.0):
				continue
			for resource_type in _operation_inputs[operation_type]:
				if needed[resource_type] == 0:
					needed[resource_type] = 1
					found.append(resource_type)
	return needed


## Returns the plant the facility should keep to spare for [param resource_type], a share of its
## use: the most that losing one unit of the plant that makes it here would take, less what its
## market could bring in its place before its stock ran out. The server takes off what the stock
## gives until the plant is rebuilt.
func _get_spare_lever(resource_type: int) -> float:
	const QUARTER := IVUnits.YEAR / 4.0
	var use := proxy.get_inventory_use(resource_type)
	if !(use > 0.0):
		return 0.0
	var makers := _resource_makers[resource_type]
	var rates := _resource_maker_rates[resource_type]
	var made := 0.0
	var lost := 0.0
	for i in makers.size():
		var operation_type := makers[i]
		var run := proxy.get_operations_run_rate(operation_type)
		if !(run > 0.0):
			continue
		made += run * rates[i]
		# What a unit could make, not what it does while others stand by to spare it.
		lost = maxf(lost, minf(run, _operation_plant_sizes[operation_type]) * rates[i])
	if !(made > 0.0):
		return 0.0
	var share := minf(lost / made * proxy.get_inventory_production_rate(resource_type) / use, 1.0)
	if !(share > 0.0):
		return 0.0
	# What is brought in comes for the next quarter's delivery, and the stock lasts until then or not.
	var covered := (proxy.get_inventory_market_source_share(resource_type)
			* minf(proxy.get_inventory_stock(resource_type) / (share * use * QUARTER), 1.0))
	return share * (1.0 - clampf(covered, 0.0, 1.0))


## Fills the class's tables of what makes each resource and what each population can't go without.
static func _index_makers() -> void:
	const NEED_TIER_EXISTENCE := Enums.NeedTiers.NEED_TIER_EXISTENCE
	var n_resources: int = _table_n_rows[&"resources"]
	var n_operations: int = _table_n_rows[&"operations"]
	var operations_table: Dictionary = IVTableData.db_tables[&"operations"]
	var wants_table: Dictionary = IVTableData.db_tables[&"wants"]
	_existence_resources.resize(_table_n_rows[&"populations"])
	_resource_makers.resize(n_resources)
	_resource_maker_rates.resize(n_resources)
	_operation_inputs.resize(n_operations)
	_operation_plant_sizes.resize(n_operations)
	var operation_modules: PackedInt32Array = operations_table[&"module"]
	var plant_sizes: PackedFloat32Array = IVTableData.db_tables[&"modules"][&"plant_size"]
	for operation_type in n_operations:
		var module_type := operation_modules[operation_type]
		_operation_plant_sizes[operation_type] = plant_sizes[module_type] if module_type != -1 else 0.0
		for column: StringName in [&"in_inventory", &"driver_in_inventory"]:
			var inputs: Array[int] = operations_table[column][operation_type]
			_operation_inputs[operation_type].append_array(PackedInt32Array(inputs))
		for column: StringName in [&"out_inventory", &"driver_out_inventory"]:
			var outputs: Array[int] = operations_table[column][operation_type]
			var rates: Array[float] = operations_table[StringName(column + "_rates")][operation_type]
			for i in outputs.size():
				_resource_makers[outputs[i]].append(operation_type)
				_resource_maker_rates[outputs[i]].append(rates[i])
	var want_populations: PackedInt32Array = wants_table[&"population"]
	var want_needs: PackedInt32Array = wants_table[&"need"]
	var tiers: PackedInt64Array = IVTableData.db_tables[&"needs"][&"tier"]
	for want in want_needs.size():
		if tiers[want_needs[want]] != NEED_TIER_EXISTENCE:
			continue
		var drawn: Array[int] = wants_table[&"in_inventory"][want]
		_existence_resources[want_populations[want]].append_array(PackedInt32Array(drawn))


## Sets [member operation_strategies] for [param operation_type], emitting
## [signal operation_strategy_changed] only on change.
func _set_operation_strategy(operation_type: int, strategy_id: int) -> void:
	if operation_strategies[operation_type] == strategy_id:
		return
	operation_strategies[operation_type] = strategy_id
	operation_strategy_changed.emit(operation_type, strategy_id)


## Authors per-operation run-rate policy and applies its server knobs — the operation analog of
## [method _author_resource_strategies]: one posture-driven strategy for all of the facility's
## operations; the server's per-interval gating then acts on it. Called wherever the facility
## posture is (re)authored.
func _author_operation_strategies() -> void:
	const CAN_HAVE := FacilityProxy.OperationsFlags.CAN_HAVE
	var strategy := _reconcile_operation_strategy()
	for operation_type in operation_strategies.size():
		if !(proxy.get_operations_flags(operation_type) & CAN_HAVE):
			continue
		_set_operation_strategy(operation_type, strategy)
		_apply_operation_knobs(operation_type, strategy)
	if held_at_seeds:
		return
	var target_margins: Dictionary[int, float] = {} # by operation_type, of an industry's makers
	for resource_type in _player_ai.get_industries():
		var support := _player_ai.get_industry_support(resource_type)
		var makers := _resource_makers[resource_type]
		var rates := _resource_maker_rates[resource_type]
		for i in makers.size():
			target_margins[makers[i]] = target_margins.get(makers[i], 0.0) - support * rates[i]
	for operation_type in target_margins:
		if proxy.get_operations_target_margin(operation_type) != target_margins[operation_type]:
			proxy.set_operations_target_margin(operation_type, target_margins[operation_type])


## Maps the facility posture to a per-operation run-rate strategy: a profit-optimizing posture
## margin-gates operations; every other posture runs AUTO (server-gated full run). A custom AI
## overrides this for richer per-operation policy (e.g. from each op's resource strategies).
func _reconcile_operation_strategy() -> int:
	if facility_strategy == FacilityStrategies.PROFITABILITY:
		return OperationStrategies.PROFIT_MAXIMIZE
	return OperationStrategies.AUTO


## Translates the operation's strategy def into the operation gate-flag bits (flags
## written only on change; preserves any other FROM_PROXY bits). The server sets the run
## rate itself.
func _apply_operation_knobs(operation_type: int, strategy: int) -> void:
	const CLEARANCE_LIMITED := FacilityProxy.OperationsFlags.CLEARANCE_LIMITED
	const FROM_PROXY_MASK := FacilityProxy.OperationsFlags.FROM_PROXY_MASK
	var def := operation_strategy_defs[strategy]
	var current := proxy.get_operations_flags(operation_type) & FROM_PROXY_MASK
	var desired := current & ~CLEARANCE_LIMITED
	if def.get(&"clearance_limited", false):
		desired |= CLEARANCE_LIMITED
	if desired != current:
		proxy.set_operations_flags(operation_type, desired)
