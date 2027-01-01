# facility_proxy.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
@abstract
class_name FacilityProxy
extends Proxy

## [FacilityProxy] represents a [PlayerProxy]'s development at a [LocusProxy].
##
## A facility runs operations enabled by modules (see corresponding data
## tables). Server-side automations translate AI intent set here into per-interval
## operation behavior. AI writes FROM_PROXY_MASK flag bits on [member flags],
## on per-op operations flags, and on per-resource inventory flags; the server
## publishes FROM_SERVER_MASK runtime signals (margin, shortage, surplus) back
## for AI to read.
##
## Indexed methods here are defensive against AI misbehavior: a setter given an
## out-of-range index, NaN, or negative value is a no-op, and a getter given an
## out-of-range index returns a safe default (0.0, 0, NAN, or an empty array).
## This lets a custom AI fail safe. See AI_ARCHITECTURE.md, "Trust the server;
## guard against AI".
##
## To modify AI, see [BaseAI] and the [code]*_base_ai.gd[/code] files.
##
## WARNING: Lives on the proxy thread. Containers and many methods are not
## threadsafe; accessing non-container properties is safe.


## Facility-level bit flags. FROM_SERVER bits (0 - 31) are signals from the
## server; FROM_PROXY bits (32 - 63) are AI commands to the server.
enum FacilityFlags {
	## Multiple critical inputs are simultaneously running below their
	## operational reserve targets.
	INPUT_CRISIS = 1 << 2,
	## Mask of all server-published signal bits.
	FROM_SERVER_MASK = (1 << 32) - 1,

	## Mask of all AI-command bits; none is defined yet at a facility's level.
	FROM_PROXY_MASK = ~((1 << 32) - 1),
}


## Per-resource inventory bit flags. FROM_SERVER bits (0 - 31) are signals from
## the server; FROM_PROXY bits (32 - 63) are AI commands to the server.
enum InventoryFlags {
	## Stock of this resource was below its critical level (see
	## [method get_inventory_critical_level]) as the facility's last interval began, before its
	## flows; the stock and levels published since are the interval's end.
	OPS_RESERVE_BREACHED = 1 << 1,
	## Stock of this resource was below its desired level (see
	## [method get_inventory_desired_level]) as the facility's last interval began, before its
	## flows.
	STRATEGIC_RESERVE_BREACHED = 1 << 2,
	## This resource can be traded: it has a trade class.
	TRADABLE = 1 << 5,
	## A can-have operation at this facility consumes this resource, its residents draw it, or the
	## builds and upkeep of the modules it can have draw it.
	CAN_HAVE_INPUT = 1 << 6,
	## A can-have operation at this facility produces or extracts this resource.
	CAN_HAVE_OUTPUT = 1 << 7,
	## The facility deals in this resource. For now the server sets it exactly where
	## [constant CAN_HAVE_INPUT] or [constant CAN_HAVE_OUTPUT] is; a port is to deal in
	## resources it neither makes nor uses as well.
	IS_MARKET = 1 << 9,
	## Mask of all server-published signal bits.
	FROM_SERVER_MASK = (1 << 32) - 1,

	## No operation may consume this resource (e.g., embargo, phase-out).
	PROHIBIT_CONSUMPTION = 1 << 33,
	## No operation may produce this resource (e.g., divestment, phase-out).
	PROHIBIT_PRODUCTION = 1 << 34,
	## Mask of all AI-command bits.
	FROM_PROXY_MASK = ~((1 << 32) - 1),
}


## Per-operation bit flags. FROM_SERVER bits (0 - 31) are signals from the
## server; FROM_PROXY bits (32 - 63) are AI commands to the server.
enum OperationsFlags {
	## This facility is equipped to run this operation.
	CAN_HAVE = 1,
	## The operation ran at a loss over the last interval at known prices.
	MARGIN_NEGATIVE = 1 << 1,
	## The operation was throttled below its intended rate last interval
	## because an input was in short supply.
	WAS_INPUT_LIMITED = 1 << 2,
	## The operation ran below its intended rate last interval because the room of an output
	## that can't be vented held it: the facility used no more of it, and its storage class
	## could hold no more.
	WAS_OUTPUT_LIMITED = 1 << 3,
	## Mask of all server-published signal bits.
	FROM_SERVER_MASK = (1 << 32) - 1,

	## Never make an output past its room for the sake of another: the operation runs only as
	## far as the room of every output that can't be vented allows, rather than making each
	## while it runs for the others.
	CLEARANCE_LIMITED = 1 << 35,
	## Mask of all AI-command bits.
	FROM_PROXY_MASK = ~((1 << 32) - 1),
}


## Field selectors for [method get_inventory_items] (bit flags; OR together).
## All select resource_type-indexed fields, so type is a resource_type. Returned
## values are in ascending bit order.
enum InventoryItems {
	STOCKS = 1,
	CARRIEDS = 1 << 1,
	CRITICAL_LEVELS = 1 << 2,
	DESIRED_LEVELS = 1 << 3,
	EXPECTED_RATES = 1 << 4,
	BUFFEREDS = 1 << 5,
	RATES = 1 << 6,
	FLAGS = 1 << 7,
}


## The lines of a facility's budget in [member budget_lines], each a year (FINANCIAL_MODEL.md,
## "Budgets"): what it has to spend, its income and what its funding lines leave it; what it
## commits, its upkeep, interest and income tax and its replacement, what wears out at its build
## cost; its business research, what its operations' R&D intensities spend of its revenue as far as
## those leave (TECHNOLOGY_MODEL.md, "Research"); and what its R&D and its expansion may spend of
## what is left. Its payouts are what remains, except at an agency's facility, which pays nothing
## out. Apart from them, what its expansion borrows past its line from the credit market, and its
## outgoings, what it pays out for its work and its purchases as they come, which its operating cash
## is kept against (see [member cash_reserve]).
enum BudgetLines {
	BUDGET_INCOME,
	BUDGET_FUNDING,
	BUDGET_UPKEEP,
	BUDGET_INTEREST,
	BUDGET_TAX,
	BUDGET_REPLACEMENT,
	BUDGET_BUSINESS_RESEARCH,
	BUDGET_RESEARCH,
	BUDGET_EXPANSION,
	BUDGET_BORROWING,
	BUDGET_OUTGOINGS,
}


## What a facility's lenders read of its own account, which it reads as they do (see
## [member credit_readings] and FINANCIAL_MODEL.md, "Risk", a borrower's default), and a treasury's
## of it ([method PlayerProxy.get_treasury_credit_reading]).
enum CreditReadings {
	READING_DEBT, ## What it owes, its builds' loans among it.
	READING_CARRIED, ## What carries its debt a year: its income past its other committed lines.
	## What carried its debt a year through the cycle: its mean, fading over five years. Its rating
	## and its debt capacity read it.
	READING_CARRIED_MEAN,
	READING_WRITTEN_OFF, ## What the credit market remembers writing off it.
	READING_RATING, ## Its credit rating, by [enum Enums.CreditRatings].
	READING_SPREAD, ## Its spread over the interest rate, a year: what debt at its rating has lost.
	## The rate the credit market lends to it at, a year: the interest rate and its spread.
	READING_RATE,
	## The rate what the credit market lent it pays, a year: the interest rate and the spread each
	## part of it was lent at, which moves toward its rate as its debt comes due.
	READING_DEBT_RATE,
	## Its credit rating as the same quarter a year before ended, by [enum Enums.CreditRatings]; NAN
	## before its record is that long.
	READING_RATING_YEAR_AGO,
	## Its debt capacity: the most it could owe with what carried its debt through the cycle covering
	## a year's interest [member interest_cover] times over. At it its builds borrow nothing more.
	READING_DEBT_CAPACITY,
}


## A buildout's kind, what its units are for (see [method get_operations_buildouts] and
## PRODUCTION_MODEL.md, "Buildouts").
enum BuildoutKinds {
	## A module's standing buildout, which rebuilds what wears of its plant still needed, or a made
	## population type's, which commissions what dies of its people still needed.
	BUILDOUT_REPLACEMENT,
	## Units of a module past what replacement rebuilds, for an operation's room, or individuals of a
	## made population type for its room.
	BUILDOUT_EXPANSION,
	## Units of a module taken down, its owner's: what they recover is made, and their construction
	## drawn ([method order_operations_teardown]).
	BUILDOUT_TEARDOWN,
}


## Who ordered a buildout (see [method get_operations_buildouts]).
enum BuildoutOrderers {
	ORDERER_PLANNER, ## The server's planner, for a module on auto.
	ORDERER_AI, ## The facility's AI.
	ORDERER_PLAYER, ## Its player.
}


## A buildout's flags (see [method get_operations_buildouts]).
enum BuildoutFlags {
	BUILDOUT_PAUSED = 1, ## Its owner paused it.
}


## What [method hold_operations_buildout] does to a buildout.
enum BuildoutHolds {
	HOLD_RESUME, ## Resumes a paused buildout.
	HOLD_PAUSE, ## Pauses it: it asks nothing until resumed, and still counts as plant to come.
	HOLD_CANCEL, ## Cancels it: what it built stays in service.
}


## The number of prices a facility's desired flow is given at (see
## [method get_inventory_desired_flow_curve]).
const N_CURVE_POINTS := 3
## How far ahead [method get_inventory_planned_addition] looks: a quarter.
const ADDITION_TIME := IVUnits.YEAR / 4.0

static var _resource_carriers := PackedInt32Array() # its storage class's carrier; -1: none
static var _resource_hauls := PackedFloat32Array() # of the haul, what moving a unit of it covers


var facility_id := -1  ## Index into [member ProxyBus.facility_proxies].
## Its name among its player's facilities, as in its owners' budget lines: its locus's name, unless
## the game start names it otherwise.
var short_name := ""
var facility_class := -1  ## [code]facility_classes.tsv[/code] row index.
## Public-sector share of this facility, often 0.0 or 1.0, sometimes mixed.
var public_sector: float
## True if this is a small focused activity (affects stats and tax treatment).
var unitary: bool
## True if this facility is its locus's port: it warehouses stock and keeps a bid and an ask
## standing, ready to trade in amounts that matter (see TRADE_MODEL.md, "Ports").
var port: bool
## True if all resource streams flow from/to inventory (no atmosphere/surface
## market).
var closed_cycle_ops: bool
## Per-source corrections multiplying this site's locus-level renewable capacity
## factor (territorial quality vs the locus baseline; 1.0 = locus value).
var solar_correction := 1.0
var wind_correction := 1.0
## What moving a unit from a stock to its user draws here of the service of the network that
## carries it, for a resource that moves the whole haul: its locus's haul, a share of its body's
## radius (see [method get_inventory_leg]).
var haul := 0.0
## Time horizon used by AI and automations (inventory reserves, resupply, etc.).
var time_horizon: float
## Region of its locus the facility stands in, or [code]&""[/code] for none; it stands on the
## locus's strata in that region and those that span the locus.
var region: StringName
## Bidirectional bit flags (see [enum FacilityFlags]). FROM_SERVER bits are
## server-authoritative; FROM_PROXY bits are proxy-authoritative. Use
## [method set_flags] to modify the proxy half.
var flags := 0
## Cash the facility keeps: it pays its owners what it holds past it, its debt counted, at the end
## of each interval (FINANCIAL_MODEL.md, "Facilities as subsidiaries"). Its owners' payout policy;
## 0.0 by default. Use [method set_cash_reserve].
var cash_reserve := 0.0
## Its owners' required return: what they require of their money, a year, lent or built. They lend
## the credit market what the facility's build budget leaves unspent only at an interest rate that
## meets it, and below it collect what it lent and are paid it; and a build is weighed at the
## interest rate or it, whichever is more, so one that returns less asks nothing of the credit
## market (FINANCIAL_MODEL.md, "Risk"). Its owners' policy; 0.0 by default. Use
## [method set_required_return].
var required_return := 0.0
## The share of what its budget leaves past its committed lines, its replacement of what wears out
## among them, that its owners leave in it for expansion, which its expansion buildouts spend
## (FINANCIAL_MODEL.md, "Budgets"; see [member budget_lines]); the server holds it below one. 0.0
## by default. Use [method set_expansion_share].
var expansion_share := 0.0
## Its interest cover: how many times over what carried its debt through the cycle must cover a
## year's interest on what it owes, which sets its debt capacity and so what its builds may borrow
## (FINANCIAL_MODEL.md, "Risk", a borrower's default; see [enum CreditReadings]). Its management's
## preference; 1.0 by default. Use [method set_interest_cover].
var interest_cover := 1.0
## Its available credit: what the facility may spend past what it holds, as of its last interval:
## its cash less what it owes, and what more it could owe before its interest at its own rate
## passed what its income carries, and what is left of each funding line that funds it, as far as
## the treasury's own such room goes (FINANCIAL_MODEL.md, "Saving and borrowing"). Its trader's
## commitments are bound by it.
var credit := 0.0
## Its budget a year as of its last interval, by [enum BudgetLines]; NAN before its first.
## Server-authoritative. Use [method get_budget_line].
var budget_lines := PackedFloat64Array()
## What its lenders read of its own account as of its last interval, by [enum CreditReadings]; NAN
## before its first. Server-authoritative. Use [method get_credit_reading].
var credit_readings := PackedFloat64Array()
## The game time of the last interval its ledger is booked through, -INF before its first: what it
## booked this quarter, over the time from the quarter's start to this, is the pace it is on.
var interval_time := -INF

# *****************************************************************************
# persisted

var player: PlayerProxy  ## Owning [PlayerProxy].
var polity: PlayerProxy  ## The polity of [member player].
var locus: LocusProxy  ## Hosting [LocusProxy].
var trader: TraderProxy  ## Paired [TraderProxy]; set when TraderProxy registers.
var trader_id := -1  ## [member TraderProxy.trader_id] of [member trader].
var joins: Array[JoinProxy] = []  ## [JoinProxy] aggregates this facility belongs to.
var market: MarketProxy  ## Set after init. Lives on markets thread!
## The expansion share held off auto (see [method hold_expansion_share]); NAN where none is.
var held_expansion_share := NAN
## The resources' research shares held off auto, by resource type, each at its share (see
## [method hold_inventory_research_share]). Resizable container — not threadsafe!
var held_research_shares: Dictionary[int, float] = {}
## The resources' spare levers held off auto, by resource type, each at its value (see
## [method hold_inventory_spare_lever]). Resizable container — not threadsafe!
var held_spare_levers: Dictionary[int, float] = {}

# *****************************************************************************


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _init() -> void:
	super()
	if _resource_carriers.is_empty():
		var resources_table: Dictionary[StringName, Variant] = _db_tables[&"resources"]
		var storage_classes: PackedInt32Array = resources_table[&"storage_class"]
		var storage_classes_table: Dictionary[StringName, Variant] = _db_tables[&"storage_classes"]
		var class_carriers: PackedInt32Array = storage_classes_table[&"carrier"]
		_resource_hauls = resources_table[&"haul"]
		_resource_carriers.resize(storage_classes.size())
		for resource_type in storage_classes.size():
			var storage_class := storage_classes[resource_type]
			_resource_carriers[resource_type] = (class_carriers[storage_class]
					if storage_class != -1 else -1)


func _clear_for_destruction() -> void:
	locus = null
	player = null
	polity = null
	trader = null
	joins.clear()
	market = null


## Detaches this facility from its locus and player, then breaks its outgoing
## refs via [method super.remove]. Called by the server side at runtime when a
## facility is removed mid-game.
func remove() -> void:
	locus.remove_facility(self)
	player.remove_facility(self)
	super.remove()


# ********************************** STATIC ***********************************

## Returns what a curve of [constant N_CURVE_POINTS] [param values] at [param prices], rising, each
## starting at [param start], gives at [param price]: linear in the log of price between the points,
## and the end point's value past either end.
static func get_curve_value(values: PackedFloat64Array, prices: PackedFloat64Array, price: float,
		start := 0) -> float:
	var last := start + N_CURVE_POINTS - 1
	if !(price > prices[start]):
		return values[start]
	if price >= prices[last]:
		return values[last]
	var k := start + 1
	while prices[k] < price:
		k += 1
	var t := log(price / prices[k - 1]) / log(prices[k] / prices[k - 1])
	return lerpf(values[k - 1], values[k], t)


## Returns the price at which a curve of [constant N_CURVE_POINTS] [param values] at
## [param prices], each starting at [param start], gives [param value]: the inverse of
## [method get_curve_value] for a curve that falls as the price rises, the end price past either
## end.
static func get_curve_price(values: PackedFloat64Array, prices: PackedFloat64Array, value: float,
		start := 0) -> float:
	var last := start + N_CURVE_POINTS - 1
	if !(value < values[start]):
		return prices[start]
	if !(value > values[last]):
		return prices[last]
	var k := start + 1
	while values[k] > value:
		k += 1
	var t := (values[k - 1] - value) / (values[k - 1] - values[k])
	return prices[k - 1] * pow(prices[k] / prices[k - 1], t)


## Returns what a unit is worth where its price stands at [param price], read within a band of
## [param replacement_cost] and [param realizable_value] as far as its market reaches by
## [param source_share] and [param sink_share] (see [method get_inventory_market_worth]).
static func get_market_worth(price: float, replacement_cost: float, realizable_value: float,
		source_share: float, sink_share: float) -> float:
	if is_nan(price):
		price = 0.0
	if price > replacement_cost:
		return price - (price - replacement_cost) * source_share
	if price < realizable_value:
		return price + (realizable_value - price) * sink_share
	return price


# ***************************** THREAD-SAFE READ ******************************

func has_development() -> bool:
	return true


## Returns the environmental capacity factor for renewable-power operation
## [param operation_type] at this facility (the locus factor scaled by this site's
## per-source correction); NAN if not a locus-modeled renewable or unavailable here.
@abstract func calculate_capacity_factor(operation_type: int) -> float


func has_markets() -> bool:
	return true


func has_inventory() -> bool:
	return true


func get_locus_name() -> StringName:
	return locus.name


func get_body_name() -> StringName:
	return locus.body_name


func get_body_flags() -> int:
	return locus.body_flags


func get_player_name() -> StringName:
	return player.name


func get_player_class() -> int:
	return player.player_class


func get_polity_name() -> StringName:
	return polity.name


# Facility flags and budget

## Returns the full bidirectional flag value (see [enum FacilityFlags]).
func get_flags() -> int:
	return flags


## Returns its budget's line [param line], a [enum BudgetLines], a year (see
## [member budget_lines]), or NAN before its first interval.
func get_budget_line(line: int) -> float:
	if line < 0 or line >= budget_lines.size():
		return NAN
	return budget_lines[line]


## Returns [param reading], a [enum CreditReadings], of what its lenders read of its own account
## (see [member credit_readings]), a rate a year or in money, or NAN before its first interval.
func get_credit_reading(reading: int) -> float:
	if reading < 0 or reading >= credit_readings.size():
		return NAN
	return credit_readings[reading]


# Operations (facility-only). Facility-only reads, plus proxy-authoritative knobs
# (flags and the target_* setters) with reverse data flow proxy -> server. Implemented
# on the server-side facility proxy against its operations component.

## Returns the capacity factor (environmental or historical limit) of operation
## [param operation_type].
@abstract func get_operations_capacity_factor(operation_type: int) -> float


## Returns the per-operation capacity factors array. Return is proxy array
## reference; read only!
@abstract func get_operations_capacity_factors() -> PackedFloat64Array


## Returns the availability of operation [param operation_type]: the share of its capacity it can
## run at, seeded or, for a renewable its locus models, its capacity factor.
@abstract func get_operations_availability(operation_type: int) -> float


## Returns the per-operation availabilities array. Return is proxy array
## reference; read only!
@abstract func get_operations_availabilities() -> PackedFloat64Array


## Returns the margin floor its owner sets operation [param operation_type]
## ([method set_operations_target_margin]).
@abstract func get_operations_target_margin(operation_type: int) -> float


## Returns whether the server's planner plans [param module_type]'s buildouts (see
## [method set_operations_module_auto]); false for an index out of range.
@abstract func is_operations_module_auto(module_type: int) -> bool


## Returns the facility's buildouts, its capital projects (PRODUCTION_MODEL.md, "Buildouts"), as
## of its last interval and in the order they were opened: each a dictionary of its "id", unique
## in the game; "module" (a [code]modules[/code] row) and "operation", the operation its units go
## to, or a teardown's come from, -1 for a replacement, whose units go back to the operations of
## its module that lost them, and for a teardown of all its module's; "population", for a
## commissioning, whose units are a made population type's individuals, that type (a
## [code]populations[/code] row), its module and operation -1, and -1 for a module's buildout
## (POPULATION_MODEL.md, "Owned populations"); "kind" ([enum BuildoutKinds])
## and "orderer" ([enum BuildoutOrderers]); "units" planned, 0.0 for a replacement, which stands,
## "built", a teardown's taken down, and "left"; "rate", its schedule in units a second,
## "start", the game time it was opened, and "pace", the share of its schedule it built over about
## a quarter; "binding", the resource of which least could be had for its schedule, -1 for none,
## and "lack", what of it the buildout went without a second, which counts as its unmet use;
## "spent" and "borrowed", in money; "return", what its units would return a year at capital's
## prices, NAN for a teardown, and "unit_cost", what a unit costs at them to build or take down;
## and "paused". A new array each call; empty but at a facility. Proxy thread only!
@abstract func get_operations_buildouts() -> Array[Dictionary]


## Returns the capitalized book value (historical cost) of [param module_type].
@abstract func get_operations_module_book_value(module_type: int) -> float


## Returns the full bidirectional flag value for operation [param operation_type].
@abstract func get_operations_flags(operation_type: int) -> int


## Returns the per-operation flags array. Return is proxy array reference;
## read only!
@abstract func get_operations_flags_array() -> PackedInt64Array


# Inventory (facility-only). A proxy-authoritative member's data flows proxy -> server.

## Returns the [enum InventoryItems] fields selected by [param items_mask] for
## [param resource_type], as an untyped Array in ascending bit order.
@abstract func get_inventory_items(resource_type: int, items_mask: int) -> Array


## Returns the stock (current quantity on hand) of [param resource_type].
@abstract func get_inventory_stock(resource_type: int) -> float


## Returns the per-resource stocks array. Return is proxy array reference;
## read only!
@abstract func get_inventory_stocks() -> PackedFloat64Array


## Returns what this facility's transit buffer will still hold of [param resource_type], of what
## is to come into its stock, when the current quarter ends (always >= 0.0). A trader counts what
## the buffer holds against the current quarter less this, and this against the next
## (PRODUCTION_MODEL.md, "A facility's flows with the market", the transit buffer).
@abstract func get_inventory_carried(resource_type: int) -> float


## Returns the per-resource carried array (see [method get_inventory_carried]). Return is proxy
## array reference; read only!
@abstract func get_inventory_carrieds() -> PackedFloat64Array


## Returns what this facility's transit buffer holds of [param resource_type] (always >= 0.0): what
## is delivered to it, less what it gave the stock or delivered, and with what it took from the
## stock for what is owed. It uses no storage. The trade flow its local price reads comes from it,
## and its trader contracts net of it (PRODUCTION_MODEL.md, "The local price: two flows and a
## stock").
@abstract func get_inventory_buffered(resource_type: int) -> float


## Returns the per-resource buffered array (see [method get_inventory_buffered]). Return is proxy
## array reference; read only!
@abstract func get_inventory_buffereds() -> PackedFloat64Array


## Returns the rate at which this facility's transit buffer gave [param resource_type] to its stock
## over its last interval: what the step took of its offer at the market's ask, and what filled the
## stock to its desired level; the trade flow in.
@abstract func get_inventory_trade_in_rate(resource_type: int) -> float


## Returns the rate at which this facility's stock gave [param resource_type] to its transit
## buffer over its last interval: what the step drew for what is owed, worth what not delivering it
## would cost, what it was sold at and its default's damages, and the surplus taken off for what is
## contracted to go out; the trade flow out.
@abstract func get_inventory_trade_out_rate(resource_type: int) -> float


## Returns the critical level of [param resource_type]: the stock the facility's operations
## and its residents' existence needs draw until resupply could land, their use over its time
## horizon. Its producers rebuild it as fast as their capacity allows. Cut back where holding it
## costs more than it is worth (see PRODUCTION_MODEL.md, "A facility's stock of a resource").
@abstract func get_inventory_critical_level(resource_type: int) -> float


## Returns the per-resource critical levels array. Return is proxy array reference;
## read only!
@abstract func get_inventory_critical_levels() -> PackedFloat64Array


## Returns the desired level of [param resource_type], never below its critical level: the
## stock the facility's production aims at, the critical level and what the AI's lever asks for
## beyond it (see [method set_inventory_level_lever]), fitted to what storage holds. Production
## closes the gap to it over a few intervals.
@abstract func get_inventory_desired_level(resource_type: int) -> float


## Returns the per-resource desired levels array. Return is proxy array reference;
## read only!
@abstract func get_inventory_desired_levels() -> PackedFloat64Array


## Returns the AI's lever on the desired level of [param resource_type] (see
## [method set_inventory_level_lever]).
@abstract func get_inventory_level_lever(resource_type: int) -> float


## Returns the per-resource level levers array. Return is proxy array reference;
## read only!
@abstract func get_inventory_level_levers() -> PackedFloat64Array


## Returns the stock of [param resource_type] the AI holds for the facility's market past its own
## use, its speculative stock (see [method set_inventory_speculative_stock]).
@abstract func get_inventory_speculative_stock(resource_type: int) -> float


## Returns the local price at which the AI holds half the speculative stock of
## [param resource_type] (see [method set_inventory_speculative_stock]).
@abstract func get_inventory_speculative_price(resource_type: int) -> float


## Returns the share of its use of [param resource_type] the AI has the facility keep plant to spare
## for (see [method set_inventory_spare_lever]).
@abstract func get_inventory_spare_lever(resource_type: int) -> float


## Returns true if [param resource_type]'s spare lever is held off auto (see
## [method hold_inventory_spare_lever]). proxy thread only!
func is_inventory_spare_lever_held(resource_type: int) -> bool:
	return held_spare_levers.has(resource_type)


## Returns the share of what its budget's committed lines leave that the facility spends on
## [param resource_type] as research and development (see [method set_inventory_research_share]).
@abstract func get_inventory_research_share(resource_type: int) -> float


## Returns true if [param resource_type]'s research share is held off auto (see
## [method hold_inventory_research_share]). proxy thread only!
func is_inventory_research_share_held(resource_type: int) -> bool:
	return held_research_shares.has(resource_type)


## Returns the net flow rate of [param resource_type] averaged over the time horizon (positive
## = the facility made more than it used, negative = it used more than it made).
@abstract func get_inventory_expected_rate(resource_type: int) -> float


## Returns the per-resource expected rates array. Return is proxy array
## reference; read only!
@abstract func get_inventory_expected_rates() -> PackedFloat64Array


## Returns the critical rate of [param resource_type], smoothed over the time horizon: the trade
## the facility must have (positive), what its operations and its residents' existence use past
## all its producers could make, or the most it can spare (negative), read where its trader could
## trade now as the desired rate is (see [method get_inventory_desired_rate]). A trader secures at
## least this where it is positive, and never commits to give more than it allows. 0.0 for a
## resource that can't be traded. See PRODUCTION_MODEL.md, "A facility's flows with the market".
@abstract func get_inventory_critical_rate(resource_type: int) -> float


## Returns the per-resource critical rates array. Return is proxy array reference; read only!
@abstract func get_inventory_critical_rates() -> PackedFloat64Array


## Returns the desired rate of [param resource_type], smoothed over the time horizon: the trade
## the facility wants, positive to take and negative to give, where its whole use and the step
## toward its desired level would meet what its producers make, read where its trader could trade
## now: at the ask its trader expects where the facility would take there, at the bid where it
## would give there, and nothing between; where its trader expects no quote, at the market's last
## sale, and where the market has none, at the facility's own price. What a buildout wants that will
## be built sooner than a trader contracts ahead is spread over that span (see
## [constant TraderProxy.CONTRACT_HORIZONS]). NAN where it has no price at all; 0.0 for a resource
## that can't be traded. See PRODUCTION_MODEL.md, "A facility's flows with the market".
@abstract func get_inventory_desired_rate(resource_type: int) -> float


## Returns the per-resource desired rates array. Return is proxy array reference; read only!
@abstract func get_inventory_desired_rates() -> PackedFloat64Array


## Returns the flow in the critical rate of [param resource_type], read as the rate is: the rate
## without its step to the critical level (see [method get_inventory_critical_step]), so what the
## facility must have over a span longer than its horizon is this flow over the span plus that
## step, once. Smoothed over the time horizon as the rate is.
@abstract func get_inventory_critical_flow(resource_type: int) -> float


## Returns the step in the critical rate of [param resource_type], read as the rate is: what the
## facility's stock must gain to reach its critical level, a quantity, negative for what it holds
## past it. Smoothed over the time horizon as the rate is.
@abstract func get_inventory_critical_step(resource_type: int) -> float


## Returns the step in the desired rate of [param resource_type], read as the rate is: what the
## facility's holder would add to its stock, a quantity, negative for what it would give. Smoothed
## over the time horizon as the rate is. NAN where the facility has no price at all.
@abstract func get_inventory_desired_step(resource_type: int) -> float


## Returns the flow in the desired rate of [param resource_type], the rate without its step toward
## the desired levels (see [method get_inventory_desired_step]), as a curve over price: at each of
## the prices [method get_inventory_curve_prices] gives, smoothed over the time horizon. What the
## facility wants over a span longer than its horizon is this flow over the span plus that step,
## once; a trader reads it at the price its order would trade at (see [method get_curve_value]).
## NANs where the facility has no price at all; empty for an index out of range.
@abstract func get_inventory_desired_flow_curve(resource_type: int) -> PackedFloat64Array


## Returns the flow in the desired rate of [param resource_type] as the facility's last interval
## found it: [method get_inventory_desired_flow_curve] before it is smoothed over the time horizon,
## at the same prices. What the facility wants now, which a trader reads for the quarter delivering
## now (TRADE_MODEL.md, "The facility trader", the window). NANs where the facility has no price at
## all; empty for an index out of range.
@abstract func get_inventory_spot_flow_curve(resource_type: int) -> PackedFloat64Array


## Returns the prices, rising and in [method MarketProxy.get_price] units, that the desired flow's
## curve of [param resource_type] is given at (see [method get_inventory_desired_flow_curve]): half
## the facility's price over its time horizon or, lower, what it would pay for a unit at its market
## now, then that price and twice it. That price is its local price (see
## [method get_inventory_local_price]) averaged in ratio over the horizon, as the curve is, the
## price at which its trader values a contract, which delivers over weeks or quarters
## (TRADE_MODEL.md, "The facility trader", the price). NANs where the facility has no price at all;
## empty for an index out of range.
@abstract func get_inventory_curve_prices(resource_type: int) -> PackedFloat64Array


## Returns what the facility used of [param resource_type] per unit time, averaged over its
## time horizon: the internal volume of its own market, and what its desired level is sized
## from (see PRODUCTION_MODEL.md, "The local price: two flows and a stock").
@abstract func get_inventory_use(resource_type: int) -> float


## Returns the per-resource uses array. Return is proxy array reference; read only!
@abstract func get_inventory_uses() -> PackedFloat64Array


## Returns the facility's local price of [param resource_type]: the price at its own market, where
## its own makers and users met in its last interval, in [method MarketProxy.get_price] units
## (PRODUCTION_MODEL.md, "The local price: two flows and a stock"). NAN where nothing here met,
## neither making, bringing in, drawing nor sending out more of it than dust: none, which a reader
## takes as no price and never as an amount. Below nothing where what is made of it past its use
## costs to be rid of (see [member PlayerProxy.environmental_charges]). What a unit is worth to the
## facility is its local price read within its band, what letting one go fetches where it has none
## ([method get_inventory_market_worth]).
@abstract func get_inventory_local_price(resource_type: int) -> float


## Returns the per-resource local prices array, NAN where none. Return is proxy array reference;
## read only!
@abstract func get_inventory_local_prices() -> PackedFloat64Array


## Returns what moving a unit of [param resource_type] from the facility's stock to the border
## costs it now, an export's leg: the local price of the service that carries it, over its share
## of [member haul] (resources.tsv, haul); 0.0 for a resource that moves for nothing, and where its
## carrier has no price, since nothing here moves what it carries until an export draws it. Its
## trader reads its curve at what an order comes to at the facility, an ask net of the leg
## (TRADE_MODEL.md, "The costs of movement").
func get_inventory_leg(resource_type: int) -> float:
	var carrier := _resource_carriers[resource_type]
	if carrier == -1 or !(haul > 0.0):
		return 0.0
	var carried := get_inventory_local_price(carrier)
	if is_nan(carried):
		return 0.0
	return haul * _resource_hauls[resource_type] * carried


## Returns the tariff the facility's polity sets on an import of [param resource_type], a share of
## the price it is bought at (see [member PlayerProxy.tariffs]). The facility expects it on all it
## imports, since it can't know who will deliver, so its trader reads its curve at what a bid comes
## to there, the bid landed with the tariff (TRADE_MODEL.md, "Tariffs"). proxy thread only!
func get_inventory_tariff(resource_type: int) -> float:
	return polity.get_tariff(resource_type) if polity else 0.0


## Returns the most recent measured net rate for [param resource_type] (positive
## = production, negative = consumption).
@abstract func get_inventory_rate(resource_type: int) -> float


## Returns the per-resource rates array. Return is proxy array reference;
## read only!
@abstract func get_inventory_rates() -> PackedFloat64Array


## Returns the most recent measured gross production rate for [param resource_type]
## (>= 0.0): the production half of [method get_inventory_rate].
@abstract func get_inventory_production_rate(resource_type: int) -> float


## Returns the most recent measured gross consumption rate for [param resource_type]
## (>= 0.0), counting operation input, maintenance and buildout draws: the consumption
## half of [method get_inventory_rate].
@abstract func get_inventory_consumption_rate(resource_type: int) -> float


## Returns the rate at which surplus [param resource_type] was disposed of over the last interval,
## where keeping it would have cost more than it is worth (>= 0.0). Disposal is not counted in
## [method get_inventory_rate].
@abstract func get_inventory_disposal_rate(resource_type: int) -> float


## Returns the per-resource disposal rates array. Return is proxy array
## reference; read only!
@abstract func get_inventory_disposal_rates() -> PackedFloat64Array


## Returns the rate at which [param resource_type] decayed over the last interval at its storage
## class's rate, from the stock and the transit buffer (>= 0.0): food spoiled, a cryogen boiled
## off, a battery's charge leaked away. Decay is not counted in [method get_inventory_rate]
## (PRODUCTION_MODEL.md, "What a facility is", decay).
@abstract func get_inventory_decay_rate(resource_type: int) -> float


## Returns the per-resource decay rates array. Return is proxy array reference; read only!
@abstract func get_inventory_decay_rates() -> PackedFloat64Array


## Returns the rate at which demand for [param resource_type] went unserved over the last
## interval (>= 0.0), counted only where this resource was what held its consumer back: an
## operation short of electricity draws less of its other inputs too, and only the
## electricity counts. Residents, buildout and maintenance count what they went without,
## maintenance all it owes as it first goes owed, never again as a backlog (see
## [method get_inventory_deferred_maintenance]; PRODUCTION_MODEL.md, "What a facility's actors
## read").
@abstract func get_inventory_unmet_rate(resource_type: int) -> float


## Returns the per-resource unmet rates array. Return is proxy array reference;
## read only!
@abstract func get_inventory_unmet_rates() -> PackedFloat64Array


## Returns the rate at which production of [param resource_type] was held back over the last
## interval because the facility used no more of it and its stock was at its levels (>= 0.0),
## counted only where this resource was the output that held its operation back. What an
## operation made anyway, running for another output, goes to stock instead, and leaves it by
## [method get_inventory_disposal_rate] if keeping it would cost more than it is worth.
@abstract func get_inventory_curtailed_rate(resource_type: int) -> float


## Returns the per-resource curtailed rates array. Return is proxy array reference;
## read only!
@abstract func get_inventory_curtailed_rates() -> PackedFloat64Array


## Returns the maintenance of [param resource_type] the facility owes (>= 0.0): what its plant
## asked and didn't get, for want of it or where buying it cost more than owing it, paid down over
## the facility's horizon as it can be had. Owing it costs efficiency and speeds wear
## ([method get_inventory_owing_cost_rate]).
@abstract func get_inventory_deferred_maintenance(resource_type: int) -> float


## Returns the per-resource deferred maintenance array. Return is proxy array reference; read only!
@abstract func get_inventory_deferred_maintenances() -> PackedFloat64Array


## Returns what owing [method get_inventory_deferred_maintenance] of [param resource_type] costs
## the plant, in money a second (>= 0.0): the efficiency it loses and the wear it speeds, each worn
## unit costing what a new one would be worth (PRODUCTION_MODEL.md, "Wear and replacement", what
## owing costs).
@abstract func get_inventory_owing_cost_rate(resource_type: int) -> float


## Returns the per-resource owing cost rates array. Return is proxy array reference; read only!
@abstract func get_inventory_owing_cost_rates() -> PackedFloat64Array


## Returns the most this facility's most tolerant consuming operation could pay per unit
## of [param resource_type], in [method MarketProxy.get_price] units, and still clear its
## margin floor, counting operations already priced below their floor. INF when nothing here
## with revenue consumes it.
@abstract func get_inventory_consumption_breakeven(resource_type: int) -> float


## Returns the per-resource consumption break-evens array. Return is proxy array
## reference; read only!
@abstract func get_inventory_consumption_breakevens() -> PackedFloat64Array


## Returns what a unit of [param resource_type] must fetch, in
## [method MarketProxy.get_price] units, for the costliest unit of production still making
## it here to clear its margin floor, as of the last interval: its merit-order price. Where
## nothing here made it, the price at which the cheapest unit would start. Only operations whose
## margin floors set their runs count (see
## PRODUCTION_MODEL.md, "What a facility's actors read"). 0.0 when that unit clears its floor
## giving it away; INF when no such operation here produces it at known prices.
@abstract func get_inventory_marginal_cost(resource_type: int) -> float


## Returns the per-resource marginal costs array. Return is proxy array
## reference; read only!
@abstract func get_inventory_marginal_costs() -> PackedFloat64Array


## Returns what a unit of [param resource_type] must fetch, in [method MarketProxy.get_price]
## units, for a new unit of the cheapest route the facility would build for it to pay, at the
## prices its capital weighs, as of the last interval: where a shortage, or a need left unmet,
## should grow its makers (see PRODUCTION_MODEL.md, "What a facility's actors read"). It holds no
## margin floor. NAN where no route here would be built for it.
@abstract func get_inventory_long_run_marginal_cost(resource_type: int) -> float


## Returns the per-resource long-run marginal costs array. Return is proxy array reference; read
## only!
@abstract func get_inventory_long_run_marginal_costs() -> PackedFloat64Array


## Returns what bringing one more unit of [param resource_type] in costs the facility now, its
## replacement cost, in [method MarketProxy.get_price] units: the ask its trader expects at its
## market, landed with its polity's tariff (see [method get_inventory_tariff]). INF where it has no
## way to bring one in, as where its trader expects no ask or the resource can't be traded. With
## [method get_inventory_realizable_value] it makes the facility's band, within which a unit is
## read at what losing it would cost (PRODUCTION_MODEL.md, "The band: what a unit costs and what it
## fetches"). Set as each interval opens; INF until the facility's first after a load.
@abstract func get_inventory_replacement_cost(resource_type: int) -> float


## Returns the per-resource replacement costs array. Return is proxy array reference; read only!
@abstract func get_inventory_replacement_costs() -> PackedFloat64Array


## Returns what letting one unit of [param resource_type] go fetches the facility now, its
## realizable value, in [method MarketProxy.get_price] units: the bid its trader expects at its
## market less moving the unit to the border (see [method get_inventory_leg]), or nothing, what
## disposing of it fetches, where that is more or its trader expects no bid. The bottom of the band
## [method get_inventory_replacement_cost] tops. Set as each interval opens; 0.0 until the
## facility's first after a load.
@abstract func get_inventory_realizable_value(resource_type: int) -> float


## Returns the per-resource realizable values array. Return is proxy array reference; read only!
@abstract func get_inventory_realizable_values() -> PackedFloat64Array


## Returns the share of what the facility uses of [param resource_type] that its market could
## supply, in [0.0, 1.0]: what its market moved over its trailing window, as its trader may trade
## there, against that and the facility's use (see [method get_inventory_use]), each averaged over
## about its time horizon; nothing where the market has moved none lately. How far the band's top
## reaches, for a reading over a span of time (see [method get_inventory_market_worth]). Set once
## each interval's commit is done; 0.0 until the facility's first after a load.
@abstract func get_inventory_market_source_share(resource_type: int) -> float


## Returns the per-resource market source shares array. Return is proxy array reference; read only!
@abstract func get_inventory_market_source_shares() -> PackedFloat64Array


## Returns the share of what the facility makes of [param resource_type] that its market could
## take, in [0.0, 1.0], read as [method get_inventory_market_source_share] reads what it could
## supply, against what the facility makes averaged over its time horizon: how far the band's bottom
## reaches. Set once each interval's commit is done; 0.0 until the facility's first after a load.
@abstract func get_inventory_market_sink_share(resource_type: int) -> float


## Returns the per-resource market sink shares array. Return is proxy array reference; read only!
@abstract func get_inventory_market_sink_shares() -> PackedFloat64Array


## Returns what bringing back a laid-up unit of the facility's makers of [param resource_type] costs
## a unit of what it makes, in [method MarketProxy.get_price] units: the cheapest return's
## break-even at the prices the facility's capital weighs, past which its desired flow's curve offers
## what its laid-up plant could make (see [method get_inventory_return_supply]). NAN where none
## could come back. Set once each interval's commit is done; NAN until the facility's first after a
## load.
@abstract func get_inventory_return_cost(resource_type: int) -> float


## Returns the per-resource return costs array. Return is proxy array reference; read only!
@abstract func get_inventory_return_costs() -> PackedFloat64Array


## Returns what of [param resource_type] the facility's laid-up plant could make a second, the units
## that would come back first, as far as their inputs could be had: what its desired flow's curve
## offers past its running plant where the price pays for bringing them back, for the quarters past
## the one delivering now (see [method get_inventory_desired_flow_curve]), and what its critical
## rate, which counts only the plant in service, leaves out. Set once each interval's commit is done;
## 0.0 until the facility's first after a load. See PRODUCTION_MODEL.md, "A facility's flows with
## the market", what laid-up plant could make.
@abstract func get_inventory_return_supply(resource_type: int) -> float


## Returns the per-resource return supplies array. Return is proxy array reference; read only!
@abstract func get_inventory_return_supplies() -> PackedFloat64Array


## Returns the most of [param resource_type] the facility's plant in service makes a second at full
## run, its inputs supplied: what its running operations would make at their capacities, beside
## what its laid-up plant could make (see [method get_inventory_return_supply]). Set once each
## interval's commit is done; 0.0 until the facility's first. Its locus's survey sums it with its
## neighbours' (see [method LocusProxy.get_survey_production_capacity]).
@abstract func get_inventory_production_capacity(resource_type: int) -> float


## Returns the per-resource production capacities array. Return is proxy array reference; read
## only!
@abstract func get_inventory_production_capacities() -> PackedFloat64Array


## Returns what the facility's plant being built will add to what it makes of [param resource_type],
## less what it draws, a second, by a quarter from now: what each expansion builds, at the pace it
## has built over the last quarter or so and as far as it has units left, run full. Negative where
## what is being built draws it. An expansion that has built nothing yet adds nothing. Set each
## interval.
@abstract func get_inventory_planned_addition(resource_type: int) -> float


## Returns what a unit of [param resource_type] is worth to the facility where its price stands at
## [param price], in [method MarketProxy.get_price] units, read within its band as far as its market
## reaches: past what bringing one in costs (see [method get_inventory_replacement_cost]), brought
## toward that cost by the share of what is used here its market could supply
## ([method get_inventory_market_source_share]), and below what letting one go fetches
## ([method get_inventory_realizable_value]), toward that by the share of what is made here it could
## take ([method get_inventory_market_sink_share]). The reading of a decision that weighs a span of
## time, as a trader's reservation does (TRADE_MODEL.md, "The facility trader", the price);
## [param price] where the band binds nothing (PRODUCTION_MODEL.md, "The band: what a unit costs and
## what it fetches"), and where it is none, NAN, what a unit at a price of nothing is worth. A
## reader of many prices of one resource reads its band once and calls [method get_market_worth].
func get_inventory_market_worth(resource_type: int, price: float) -> float:
	return get_market_worth(price, get_inventory_replacement_cost(resource_type),
			get_inventory_realizable_value(resource_type),
			get_inventory_market_source_share(resource_type),
			get_inventory_market_sink_share(resource_type))


## Returns the amount of storage class [param storage_type] currently in use
## (local stocks plus remote stores).
@abstract func get_inventory_storage_used(storage_type: int) -> float


## Returns the price of storage class [param storage_type]'s space at this facility, what keeping a
## unit of its capacity for a second costs: no more than its stores' running cost while what the
## class holds is well within what they make, more as it nears that and past it, where the class's
## overflow improvises space (storage_classes.schema.md). NAN for a class with no space of its own,
## and where its space has no price, nothing of the class held here. A level is held as far as its
## space pays for it, and what can only be kept is priced below nothing, as far as what keeping it
## costs (see PRODUCTION_MODEL.md, "Storage and its rent").
@abstract func get_inventory_storage_rent(storage_type: int) -> float


## Returns how long storage class [param storage_type] could carry the last interval's flows
## through it, in sim time: its capacity over its members' gross throughput, each member at
## the larger of what the facility made and what it used of it. INF when nothing flowed, and
## before the first interval. Much less than an interval means the class's stock says little
## about the next one. A resource with no storage class holds unbounded stock, as though its
## turnover were INF.
@abstract func get_inventory_storage_turnover_time(storage_type: int) -> float


## Returns the per-storage-class turnover times array. Return is proxy array
## reference; read only!
@abstract func get_inventory_storage_turnover_times() -> PackedFloat64Array


## Returns the quantity of [param resource_type] this facility owns stored
## remotely at the given facility. Proxy thread only!
@abstract func get_inventory_remote_store(facility_id_: int, resource_type: int) -> float


## Returns the full bidirectional flag value for resource [param resource_type].
@abstract func get_inventory_flags(resource_type: int) -> int


## Returns the per-resource flags array. Return is proxy array reference;
## read only!
@abstract func get_inventory_flags_array() -> PackedInt64Array


## Returns this facility's [MarketProxy], or null if not yet set.
func get_market() -> MarketProxy:
	return market


# ******************************** AI METHODS *********************************

## Sets [member gui_name] and marks the proxy dirty. Reverse-flow:
## proxy -> server.
@abstract func set_gui_name(new_gui_name: String) -> void


## Sets the [code]FROM_PROXY_MASK[/code] bits of [member flags] to
## [param value], preserving the server-authoritative
## [code]FROM_SERVER_MASK[/code] bits. Proxy-authoritative: this change
## flows proxy -> server.
@abstract func set_flags(value: int) -> void


## Sets [member cash_reserve] (>= 0.0), in money. Proxy-authoritative: this change flows
## proxy -> server. No-op on a negative value or NAN.
@abstract func set_cash_reserve(value: float) -> void


## Sets [member required_return] (>= 0.0), a year. Proxy-authoritative: this change flows
## proxy -> server. No-op on a negative value or NAN.
@abstract func set_required_return(value: float) -> void


## Sets [member interest_cover] (> 0.0). Proxy-authoritative: this change flows proxy -> server.
## No-op on a value of nothing or less or NAN.
@abstract func set_interest_cover(value: float) -> void


## Sets [member expansion_share], from 0.0 to 1.0. Proxy-authoritative: this change flows proxy ->
## server. No-op on a value out of that range or NAN, or where the share is held (see
## [method hold_expansion_share]).
@abstract func set_expansion_share(value: float) -> void


## Holds [member expansion_share] off auto at [param value], as [method set_expansion_share] takes
## it, until [method release_expansion_share].
@abstract func hold_expansion_share(value: float) -> void


## Returns true if [member expansion_share] is held off auto (see [method hold_expansion_share]).
## Proxy thread only!
func is_expansion_share_held() -> bool:
	return !is_nan(held_expansion_share)


## Returns [member expansion_share] to auto, where [method set_expansion_share] sets it again. It
## keeps its share until then.
func release_expansion_share() -> void:
	held_expansion_share = NAN


## Sets the [code]FROM_PROXY_MASK[/code] bits of operations flags for
## [param operation_type] to [param value]. Proxy-authoritative: this
## change flows proxy -> server. No-op on an out-of-range index.
@abstract func set_operations_flags(operation_type: int, value: int) -> void


## Sets the margin floor of operation [param type]: money that a unit of its effective rate must
## earn past its costs for it to run. Below zero the owner runs it at a loss down to that, as in a
## crisis or to keep a strategic industry running; past what it can earn, it idles.
## Proxy-authoritative: this change flows proxy -> server. No-op on an out-of-range index, or a
## [param value] that isn't finite.
@abstract func set_operations_target_margin(type: int, value: float) -> void


## Orders a buildout of [param units] units of [param module_type], to go to its operation
## [param operation_type], over [param build_time] seconds, or where that is nothing or less over
## the module's build time ([code]build_time[/code] in [code]modules.tsv[/code]), past what the
## server's planner opens (PRODUCTION_MODEL.md, "Buildouts", the planner and the AI). The server opens
## it at the facility's next interval and funds and prices it as any buildout: it runs only as far as
## its funding carries it and the step's prices ration what it draws. [param orderer] is who ordered
## it, [constant ORDERER_AI] or [constant ORDERER_PLAYER]. A bad order is dropped: an index out of
## range, an operation not of the module, or units not above nothing. Proxy-authoritative: this
## order flows proxy -> server.
@abstract func order_operations_buildout(module_type: int, operation_type: int, units: float,
		build_time := 0.0, orderer := BuildoutOrderers.ORDERER_AI) -> void


## Orders a teardown of [param units] units of [param module_type], of its operation
## [param operation_type] or where that is -1 of all its operations, over [param time] seconds, or
## where that is nothing or less over the module's build time: its units are taken down, the
## laid-up first, what they recover made and the construction their teardown takes drawn
## ([code]teardown_cost[/code] in [code]modules.tsv[/code]; PRODUCTION_MODEL.md, "Buildouts").
## The server opens it at the facility's next interval and takes down only as far as the step's
## prices ration that construction; it pays for it from the facility's cash as it is drawn, never
## from the build budget. [param orderer] is who ordered it. A bad order is dropped, as
## [method order_operations_buildout] drops one. Proxy-authoritative: this order flows proxy ->
## server.
@abstract func order_operations_teardown(module_type: int, operation_type: int, units: float,
		time := 0.0, orderer := BuildoutOrderers.ORDERER_AI) -> void


## Orders a review of the facility's plant at its next interval, before the quarter's: what it would
## build, bring back, keep to spare and let wear out is settled again, at the prices, levers and
## tariffs of the time (PRODUCTION_MODEL.md, "Buildouts"). For when something has changed that it
## can't yet have felt, such as a supplier cut off or a lever moved; the server calls one itself
## where what its use and its plant do has strayed far enough. It costs the server as much as a
## quarter's review, so order it on a change, never by habit. Proxy-authoritative: this order flows
## proxy -> server.
@abstract func order_operations_review() -> void


## Pauses, resumes or cancels buildout [param id] (see [method get_operations_buildouts]) at the
## facility's next interval, as [param hold] says ([enum BuildoutHolds]). Only its owner pauses or
## cancels a buildout, as only an owner scraps. An id the facility has none of is dropped.
## Proxy-authoritative: this flows proxy -> server.
@abstract func hold_operations_buildout(id: int, hold: int) -> void


## Sets whether the server's planner plans [param module_type]'s buildouts, true by default
## (PRODUCTION_MODEL.md, "Buildouts", the planner and the AI). Off auto, it opens nothing for the
## module. Proxy-authoritative: this change flows proxy -> server. No-op on an out-of-range index.
@abstract func set_operations_module_auto(module_type: int, is_auto: bool) -> void


## Sets the [code]FROM_PROXY_MASK[/code] bits of inventory flags for
## [param resource_type] to [param value]. Proxy-authoritative: this
## change flows proxy -> server. No-op on an out-of-range index.
@abstract func set_inventory_flags(resource_type: int, value: int) -> void


## Sets how much stock of [param type] the facility holds beyond its critical level, against an
## interruption or as a stockpile, in time horizons of its use: 0.0 holds none. The server sizes
## the desired level from it, caps it and fits it to storage (see
## [method get_inventory_desired_level]). Proxy-authoritative: this change flows proxy ->
## server. No-op on an out-of-range index or invalid value.
@abstract func set_inventory_level_lever(type: int, value: float) -> void


## Sets the stock of [param type] the facility holds for its market past its own use, its
## speculative stock, to [param quantity], and the local price it holds it at to [param price]: it
## holds half of it at [param price], toward all of it as its price falls and toward none as it
## climbs, never either, so that it keeps something to sell however high its price climbs and room
## to buy however low it falls (PRODUCTION_MODEL.md, "A facility's stock of a resource", the
## speculative stock). 0.0 holds none. The server holds it past the desired level as far as its
## storage class has room, or a new store's space can be built, and never disposes of it.
## Proxy-authoritative: this change flows proxy -> server. No-op on an out-of-range index or a
## negative or infinite value.
@abstract func set_inventory_speculative_stock(type: int, quantity: float, price: float) -> void


## Sets how much plant making [param type], or taking it where it is a waste, the facility keeps past
## what it would run, as a share of its use of it, [param value]: 0.0 asks none. The server adds it
## to what the facility's own experience of how far its use and its making stray has it keep, and at
## each review builds, keeps and replaces the plant for both, as far as their users would pay for it
## (PRODUCTION_MODEL.md, "Capacity: build what can run", plant kept to spare). So it is for what an
## owner foresees and the facility hasn't lived through, such as the loss of its one reactor or a
## supplier it could be cut off from; [method order_operations_review] has it acted on before the
## next review. Proxy-authoritative: this change flows proxy -> server. No-op on an out-of-range
## index or a negative or infinite value, or where the lever is held (see
## [method hold_inventory_spare_lever]).
@abstract func set_inventory_spare_lever(type: int, value: float) -> void


## Holds the spare lever of [param type] off auto at [param value], as
## [method set_inventory_spare_lever] takes it, until [method release_inventory_spare_lever]. No-op
## on an out-of-range index or a negative or infinite value.
@abstract func hold_inventory_spare_lever(type: int, value: float) -> void


## Returns the spare lever of [param type] to auto, where [method set_inventory_spare_lever] sets it
## again. It keeps its value until then.
func release_inventory_spare_lever(type: int) -> void:
	held_spare_levers.erase(type)


## Sets the share of what its budget leaves past its committed lines (see [member budget_lines])
## that the facility spends on [param type] each interval as research and development, an operating
## expense, before its builds take their share of the same: 0.0 spends none. It buys only what the
## facility can trade or make, and what it buys is its owner's research (TECHNOLOGY_MODEL.md,
## "Research"): a patch for an agency's research by its allocation.
## Proxy-authoritative: this change flows proxy -> server. No-op on an out-of-range index or a value
## outside [0.0, 1.0], or where the share is held (see [method hold_inventory_research_share]).
@abstract func set_inventory_research_share(type: int, value: float) -> void


## Holds the research share of [param type] off auto at [param value], as
## [method set_inventory_research_share] takes it, until [method release_inventory_research_share].
## No-op on an out-of-range index or a value outside [0.0, 1.0].
@abstract func hold_inventory_research_share(type: int, value: float) -> void


## Returns the research share of [param type] to auto, where [method set_inventory_research_share]
## sets it again. It keeps its share until then.
func release_inventory_research_share(type: int) -> void:
	held_research_shares.erase(type)
