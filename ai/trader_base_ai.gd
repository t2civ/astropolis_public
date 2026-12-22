# trader_base_ai.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name TraderBaseAI
extends BaseAI

## Default AI for every trader.
##
## To implement a custom trader AI, extend this class and add
## [code]const OVERRIDE_AI := true[/code].[br][br]
##
## Traders are paired 1-to-1 with facilities. This trader contracts toward its facility's desired
## rate of each resource over the coming horizon, within what its facility's critical rate and its
## credit allow, and prices its quotes in its facility's interest: taking what is offered within its
## facility's price, and otherwise quoting where other traders trade, conceding toward that price
## only as the market leaves its want unanswered; in a two-sided posture it also keeps a quote
## standing on the other side (TRADE_MODEL.md, "The facility trader"). It reads its facility's
## rates, prices and transit buffer, never its stock, and trades in the posture and resource
## strategies its facility's AI authors (it trusts that these already incorporate player
## strategies).[br][br]
##
## A facility-paired trader orders delivery/pickup [b]only at its own facility's locus[/b], or at
## the cyber market for a cyber resource: the order helpers resolve the delivery market
## internally. The future transport trader will be this same class running different strategies,
## discriminated by [member TraderProxy.facility_id] == -1 — all facility-paired behavior is gated
## on that pairing.[br][br]
##
## Order memory ([member _asks] / [member _bids]) is [b]optimistic on every
## order[/b]: SET semantics are absolute (a new order replaces the resting one,
## quantity 0 cancels), so writing memory at call time is always safe. The market
## sends no per-order echoes; instead every position notification carries the
## trader's ask/bid as it last set them, resting or still waiting for the market's
## match, which reconciles memory (see
## [method _on_positions_changed]). Old-quarter orders are purged by the market
## without echoes, so memory self-cleans by the same rule each interval (see
## [method _drop_expired_memory]).[br][br]
##
## TODO: Need API so trader can refresh memory if needed. E.g., for Trader,
## all the trade memory is known by server market. Could be packaged and sent
## back if AI loses memory.


## Trader-posture strategies.
enum TraderStrategies {
	## Init / no-op. Trader should quickly move on to something (usuaally
	## FACILITY_SUPPORT) and start trading.
	INIT,
	## Trade primarily to service the facility's operational needs — replenish
	## inputs, clear outputs. Analog: a procurement / sales desk inside a
	## manufacturing firm.
	FACILITY_SUPPORT,
	## Trade to maximize the trader's own P&L; accept some operational risk
	## to the facility. Analog: a proprietary commodity-trading desk.
	PROFIT_FOCUS,
	## Minimize trading risk; carry ample buffer stock; avoid speculative
	## positions. Analog: utility-style fuel procurement.
	CONSERVATIVE,
	## Pursue spreads and arbitrage aggressively; tolerate inventory
	## volatility. Analog: an arbitrageur.
	OPPORTUNISTIC,
	## Subordinate trading to the owning player's policy — embargoes, dumping,
	## stockpiling — even at facility cost. Analog: state-owned trading
	## enterprise.
	POLICY_AGENT,
	## Trade as its locus's port: keep a lot standing on both sides of every resource the facility
	## deals in, ready to trade in amounts that matter (see TRADE_MODEL.md, "Ports"). The posture
	## of a port's trader. Analog: a merchant wholesaler; a ship chandler to the transports that
	## call.
	MERCHANT,
	N_BASE_TRADER_STRATEGIES,
}

## Per-resource trading strategies.
enum ResourceStrategies {
	## No special stance: contract toward the facility's desired rate on whichever side it asks.
	NEUTRAL,
	## Hold minimal inventory; replenish in small, frequent lots. Analog:
	## lean-manufacturing inputs.
	JUST_IN_TIME,
	## Build inventory well beyond operational need; willing to pay
	## above-market to accumulate. Analog: strategic petroleum reserve,
	## semiconductor stockpile.
	STRATEGIC_RESERVE,
	## Wind down holdings aggressively; sell at unfavorable prices if needed.
	## Analog: divestiture from an asset class.
	LIQUIDATE,
	## Withhold supply from market regardless of price. Analog: OPEC
	## production cut, sovereign export ban.
	HOARD,
	## Sell into the market at depressed prices to clear inventory or harm
	## competing suppliers. Analog: predatory dumping, fire sale.
	DUMP,
	## Build inventory in expectation of price rise; accept carrying cost.
	## Analog: contango trade, commodity bull bet.
	SPECULATIVE_LONG,
	## Defer purchases and run down inventory in expectation of price decline.
	## Analog: shorting commodities.
	SPECULATIVE_SHORT,
	## Do not trade this resource externally; rely on the facility's own
	## production / consumption. Analog: import substitution, closed-cycle
	## process.
	AUTARKIC,
	## Facility produces surplus of this resource; push to market aggressively.
	## Analog: export-oriented industry.
	EXPORT_FOCUS,
	## Facility critically needs this resource; pay a premium to secure
	## continuity. Analog: critical-input procurement under shortage.
	IMPORT_PRIORITY,
	## No standing position; act only on price dislocations. Analog: arbitrage
	## / value buying.
	OPPORTUNISTIC,
	## Run holdings down gradually as part of an orderly exit; sell into
	## rallies, do not add to position. Distinct from [code]LIQUIDATE[/code],
	## which accepts unfavorable prices to clear immediately. Analog: a
	## divesting fund quietly reducing a position over months.
	WIND_DOWN,
	N_BASE_RESOURCE_STRATEGIES,
}


## Least a trader takes its facility's price to be, as a share of the market's: a facility that
## prices a resource at nothing would give it away.
const OWN_PRICE_FLOOR := 0.001
## How many of its facility's time horizons ahead a trader contracts (def key
## [code]contract_horizons[/code] overrides per resource strategy): about a year for a facility on
## Earth, further for one resupplied seldom, as far as [constant TraderProxy.MAX_FORWARD_QUARTERS]
## reaches. The current quarter is always held whole.
const CONTRACT_HORIZONS := 12.0
## How many quarters ahead a two-sided posture keeps its lots standing (def key
## [code]standing_quarters[/code] overrides per posture), within
## [constant TraderProxy.MAX_FORWARD_QUARTERS]: three years, so that a transport contracting a
## resupply a voyage ahead finds a lot to take.
const STANDING_QUARTERS := 12
## Share of its facility's credit a trader may commit past its facility's own flow, in the lots a
## two-sided posture keeps standing: what its open longs and resting bids will cost less what its
## open shorts will earn (def key [code]credit_share[/code] overrides per posture).
const CREDIT_SHARE := 0.5
## Re-quote a standing order when its price drifts beyond this fraction of its price.
const PRICE_TOLERANCE := 0.005
## Re-quote a standing order when its desired quantity drifts beyond this fraction.
const QTY_TOLERANCE := 0.1
## How far below its own ask a trader's own bid stands, and its ask above its own bid, as a share of
## the price: 2^-52, the least step a float can take, where a trader quotes to the cent
## (TRADE_MODEL.md, "A trader crossing itself").
const PRICE_STEP := 2.220446049250313e-16


## Trader-posture strategy definitions; index = [enum TraderStrategies] value.
## [code]credit_share[/code] sets the share of its facility's credit the trader may commit (see
## [constant CREDIT_SHARE]). The [code]two_sided[/code] switch keeps lots standing on every resource
## the facility deals in (see [method is_market_resource]), for which the facility AI holds stock
## against its market's swings: the trader keeps a quote standing on the side its gap doesn't ask
## for, [code]standing_quarters[/code] ahead (see [constant STANDING_QUARTERS] and
## [method _plan_resource]).
static var trader_strategy_defs: Array[Dictionary] = [
	{}, # INIT
	{}, # FACILITY_SUPPORT
	{}, # PROFIT_FOCUS
	{}, # CONSERVATIVE
	{}, # OPPORTUNISTIC
	{}, # POLICY_AGENT
	{&"two_sided": true}, # MERCHANT
]

## Per-resource strategy definitions; index = [enum ResourceStrategies] value. The switches
## [code]buy[/code] and [code]sell[/code] select the sides on which the trader contracts toward its
## facility's desired rate; an entry with neither trades nothing. Tuning keys:
## [code]contract_horizons[/code] (see [constant CONTRACT_HORIZONS]), [code]price_tol[/code] and
## [code]qty_tol[/code]. A stockpile or a shortage reaches the trader through the desired rate,
## which the facility's levels move.
static var resource_strategy_defs: Array[Dictionary] = [
	{&"buy": true, &"sell": true}, # NEUTRAL
	{}, # JUST_IN_TIME
	{&"buy": true, &"sell": true}, # STRATEGIC_RESERVE
	{}, # LIQUIDATE
	{}, # HOARD
	{}, # DUMP
	{}, # SPECULATIVE_LONG
	{}, # SPECULATIVE_SHORT
	{}, # AUTARKIC
	{&"buy": true, &"sell": true}, # EXPORT_FOCUS
	{&"buy": true, &"sell": true}, # IMPORT_PRIORITY
	{}, # OPPORTUNISTIC
	{&"sell": true}, # WIND_DOWN
]


## Member names persisted by save/load (interval timing inherited from BaseAI).
const PERSIST_PROPERTIES: Array[StringName] = [
	&"_last_interval",
	&"_next_interval",
	&"trader_strategy",
	&"resource_strategies",
	&"_asks",
	&"_bids",
	&"_ask_searches",
	&"_bid_searches",
]


static var _table_n_rows := IVTableData.table_n_rows
## Per-resource 0/1; trade_class == CYBER (orders route to the cyber market). Built once.
static var _cyber_resource: PackedByteArray


var proxy: TraderProxy


# *****************************************************************************
# persisted

## Trader-posture strategy. See [enum TraderStrategies].
var trader_strategy := 0
## Per-resource strategies. See [enum ResourceStrategies].
var resource_strategies: PackedInt32Array


## Memory of open asks, keyed at this trader's order-key width (see [member _key_width]):
## the 2-element instrument [resource_type, ordinal_quarter] for a facility trader (one
## market per resource makes the locus redundant), or 3-element [resource_type,
## ordinal_quarter, locus_id] for a transport trader (which trades a resource at many
## loci). Values are [quantity, price]; unique per key. Mirrors this trader's ask at the
## market, refreshed via position notifications.
var _asks: Dictionary[PackedInt32Array, PackedFloat64Array] = {}

## Memory of open bids, keyed like [member _asks] with values [quantity, price].
var _bids: Dictionary[PackedInt32Array, PackedFloat64Array] = {}

## The searches for a buyer for what this trader would sell, keyed like [member _asks]: when its
## want opened or the market last answered it, moved on by the time its want has since stood
## closed, the time it gives itself to find one, the price it started from, what its order left
## resting as it last quoted, and the price it last quoted at in a quarter past the one delivering
## now, 0.0 where it never did (see [method _plan_resource]).
var _ask_searches: Dictionary[PackedInt32Array, PackedFloat64Array] = {}

## The searches for a seller of what this trader would buy, as [member _ask_searches].
var _bid_searches: Dictionary[PackedInt32Array, PackedFloat64Array] = {}

# *****************************************************************************

var _facility_ai: FacilityBaseAI
var _facility: FacilityProxy  # paired facility proxy

# Facility-trader auxiliary: this trader's positions keyed by the 2-element instrument
# [resource_type, ordinal_quarter], locus projected out (unique per instrument because a
# facility trades each resource in exactly one market — home or cyber). Maintained in
# _on_positions_changed, seeded in ai_init. Stays empty for a transport trader, which is
# inherently multi-locus and works off proxy.positions directly.
var _positions_by_instrument: Dictionary[PackedInt32Array, PackedFloat64Array] = {}
# This trader's cyber market id, resolved once in ai_init; the routing target for cyber
# resources (see _delivery_market_id). -1 for a transport trader.
var _cyber_market_id := -1
# Width of this trader's order keys (_asks / _bids / _on_positions_changed): 2 for a
# facility trader ([resource, quarter]), 3 for a transport trader ([resource, quarter,
# locus_id]). Set in ai_init.
var _key_width := 2
# Per resource, what its facility foresees of how far ahead this interval's quotes reach, in sim
# time; 0.0 where it isn't traded.
var _windows: PackedFloat64Array
# Per resource, this interval's positions of quarters past, net: settlement goes on delivering them
# at its pace, so they count in the current quarter.
var _past_dues: PackedFloat64Array
# This interval's quotes, one entry per instrument: its key, the ask and the bid its gap wants and
# those a two-sided posture keeps standing on the other side, the ask's and the bid's price, the
# resource's def and its lot. Built by _plan_resource, cut by _bound_commitments and placed by
# _place_quotes.
var _plan_keys: Array[PackedInt32Array] = []
var _plan_asks: PackedFloat64Array
var _plan_bids: PackedFloat64Array
var _plan_standing_asks: PackedFloat64Array
var _plan_standing_bids: PackedFloat64Array
var _plan_ask_prices: PackedFloat64Array
var _plan_bid_prices: PackedFloat64Array
var _plan_defs: Array[Dictionary] = []
var _plan_lots: PackedFloat64Array
# The instruments this interval's quotes cover; an order resting on any other is cancelled.
var _planned: Dictionary[PackedInt32Array, bool] = {}
# Collect-then-act key scratch for _drop_expired_memory() and _cancel_unplanned().
var _expired_keys: Array[PackedInt32Array] = []


# ********************************** STATIC ***********************************

## True if inventory [param flags] mark a resource a two-sided posture keeps lots standing on:
## tradable, and one the facility deals in.
static func is_market_resource(flags: int) -> bool:
	const TRADABLE := FacilityProxy.InventoryFlags.TRADABLE
	const IS_MARKET := FacilityProxy.InventoryFlags.IS_MARKET
	return (flags & TRADABLE) != 0 and (flags & IS_MARKET) != 0


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _init() -> void:
	super()
	var n_resources: int = _table_n_rows[&"resources"]
	resource_strategies.resize(n_resources)
	_windows.resize(n_resources)
	_past_dues.resize(n_resources)
	if _cyber_resource.is_empty():
		const TRADE_CLASS_CYBER := Enums.TradeClasses.TRADE_CLASS_CYBER
		var resources_table: Dictionary[StringName, Variant] = IVTableData.db_tables[&"resources"]
		var trade_classes: PackedInt64Array = resources_table[&"trade_class"]
		_cyber_resource.resize(trade_classes.size())
		for resource_type in trade_classes.size():
			_cyber_resource[resource_type] = 1 if trade_classes[resource_type] == TRADE_CLASS_CYBER else 0


func _clear_for_destruction() -> void:
	proxy = null
	_facility_ai = null
	_facility = null


func bind_proxy(proxy_: Proxy) -> void:
	proxy = proxy_ as TraderProxy


func ai_init() -> void:
	proxy.positions_changed.connect(_on_positions_changed)
	if proxy.facility_id == -1:
		_key_width = 3 # transport: order keys carry the delivery locus (see _key_width)
		return # transport trader: not facility-paired; transport strategies TBD
	_facility = proxy.facility
	_cyber_market_id = proxy.market.cyber_market_id
	# Seed the instrument-keyed view from any positions predating this connection (e.g.
	# on load); _on_positions_changed keeps it current thereafter.
	for position_key in proxy.positions:
		_positions_by_instrument[position_key.slice(0, 2)] = proxy.positions[position_key]
	_facility_ai = Proxy.proxy_bus.facility_ais[proxy.facility_id]
	assert(_facility_ai, "TraderBaseAI expects facility's AI to be FacilityBaseAI")
	_facility_ai.trader_strategy_changed.connect(_on_facility_trader_strategy_changed)
	_facility_ai.facility_resource_strategy_changed.connect(_on_facility_resource_strategy_changed)
	# The facility may have authored its strategies before we connected (init order
	# across entity types is not guaranteed), so re-sync them now.
	trader_strategy = _facility_ai.trader_strategy
	for resource_type in resource_strategies.size():
		var facility_strategy := _facility_ai.facility_resource_strategies[resource_type]
		resource_strategies[resource_type] = _trader_strategy_for_facility(facility_strategy)


## Each interval contracts every resource its facility flags
## [constant FacilityProxy.InventoryFlags.TRADABLE] toward the facility's desired rate, as its
## strategy's def directs, a two-sided posture quoting both sides of each one its facility deals in
## (see [method _plan_resource]); cuts the lots it would keep standing to what its facility's credit
## allows (see [method _bound_commitments]); then places the quotes and cancels any order resting
## outside them.
func process_ai_interval(delta: float) -> void:
	const TRADABLE := FacilityProxy.InventoryFlags.TRADABLE
	var market := proxy.market
	if !market or !_facility:
		return # no market yet, or transport trader (transport strategies TBD)
	_drop_expired_memory()
	_clear_plan()
	_past_dues.fill(0.0)
	var current_quarter := proxy.ordinal_qtr
	for key in _positions_by_instrument:
		if key[1] < current_quarter:
			_past_dues[key[0]] += _positions_by_instrument[key][0]
	var posture_def := trader_strategy_defs[trader_strategy]
	var standing_quarters := 0
	if posture_def.get(&"two_sided", false):
		standing_quarters = posture_def.get(&"standing_quarters", STANDING_QUARTERS)
	for resource_type in resource_strategies.size():
		if _stop:
			return # cooperative bail; nothing placed, so the last interval's quotes stand
		_windows[resource_type] = 0.0
		var flags := _facility.get_inventory_flags(resource_type)
		if !(flags & TRADABLE):
			continue
		var def := resource_strategy_defs[resource_strategies[resource_type]]
		_plan_resource(resource_type, market, def,
				standing_quarters if is_market_resource(flags) else 0, delta)
	_bound_commitments(posture_def)
	_place_quotes()


## Plans this interval's quotes for [param resource_type] under its strategy's [param def]. The
## trader contracts the coming window, the def's [code]contract_horizons[/code] of its facility's
## time horizon and the rest of the current quarter at least, toward its facility's desired rate,
## net of its positions and of what its facility's transit buffer holds, and never past what the
## facility could spare, past the quarter delivering now with what its laid-up plant could make
## (TRADE_MODEL.md, "The facility trader", the window and contracted flow, and bounds).[br][br]
##
## Each quote is priced in the facility's interest: it takes others' quotes within its facility's
## price at their prices, and otherwise opens where others trade and concedes toward its facility's
## price as long as the market leaves its want unanswered, what the others' quotes leave of its want
## resting where its search stands; never past that price read within its band as far as its market
## reaches ([method FacilityProxy.get_inventory_market_worth]; TRADE_MODEL.md, "The facility
## trader", the price). A search holds where it stood while its want stands closed, its
## clock stopped for the [param elapsed] since the last interval, and one on a later quarter stands
## no further from its facility's price than the nearest sooner quarter's last quoted as a later
## quarter's. It reads others' quotes at its own scale, past orders under
## [constant MarketProxy.SLIVER_SHARE] of its lot, what its facility moves of the resource in an
## [constant INTERVAL] but no less than an amount that matters ([method TraderProxy.get_lot]), and
## quotes its gaps from the amount that matters up. A two-sided posture, [param standing_quarters]
## more than none, keeps a lot standing in each quarter out to that many ahead on each side the def
## trades where its gap asks for less than a lot and takes no quote of another's, in the gap's place
## (TRADE_MODEL.md, "Ports, as built").
func _plan_resource(resource_type: int, market: MarketProxy, def: Dictionary,
		standing_quarters: int, elapsed: float) -> void:
	var standing := standing_quarters > 0
	var buys: bool = def.get(&"buy", false)
	var sells: bool = def.get(&"sell", false)
	var desired_step := _facility.get_inventory_desired_step(resource_type)
	if !(buys or sells) or is_nan(desired_step):
		return # not traded: any order resting on it is cancelled with the unplanned
	var curve_prices := _facility.get_inventory_curve_prices(resource_type)
	if !(curve_prices[0] > 0.0):
		return
	var critical_step := _facility.get_inventory_critical_step(resource_type)
	var desired_flows := _facility.get_inventory_desired_flow_curve(resource_type)
	var spot_flows := _facility.get_inventory_spot_flow_curve(resource_type)
	# The market price, its last real trade of any quarter, NAN where none, among the traders this
	# one may deal with.
	var reference_price := market.get_price(resource_type, proxy.player_id)
	var critical_flow := _facility.get_inventory_critical_flow(resource_type)
	var critical := _facility.get_inventory_critical_rate(resource_type)
	var contract_horizons: float = def.get(&"contract_horizons", CONTRACT_HORIZONS)
	var horizon := _facility.time_horizon
	var window := maxf(horizon * contract_horizons, 0.0)
	var spare := maxf(-critical, 0.0) # the most its facility could spare
	# What an ask comes to at its facility is what its leg to the border leaves of it, so the curve
	# is read there, and an ask stands that much above what its facility would take (TRADE_MODEL.md,
	# "The costs of movement, as built", the trader's accounting).
	var leg := _facility.get_inventory_leg(resource_type)
	# Past the quarter delivering now its laid-up plant could be back, and its curve offers what that
	# plant could make where the price pays for bringing it back: held to its plant in service, a
	# seller quoted nothing in its later quarters once that plant's spare was sold, and its market
	# showed no price for the plant laid up. It gives that only at a price past what bringing it back
	# costs, which its curve's few points blur: read between them, a seller sold it for less
	# (TRADE_MODEL.md, "Where it stands", a seller quotes what its laid-up plant would make).
	var laid_up := _facility.get_inventory_return_supply(resource_type)
	var return_cost := _facility.get_inventory_return_cost(resource_type)
	var later_spare := maxf(laid_up - critical, 0.0)
	var laid_up_price := return_cost + leg # NAN where none could come back, which no price passes
	var use := _facility.get_inventory_use(resource_type)
	var buffered := _facility.get_inventory_buffered(resource_type)
	var carried := _facility.get_inventory_carried(resource_type)
	# A lot is what its facility moves of the resource in an interval, so that its fills move what
	# the facility trades and not prices alone (TRADE_MODEL.md, "What was tried", ports and the
	# floor), and never dust, which priced nothing and moved prices with nothing behind them
	# (TRADE_MODEL.md, "Where it stands", the book counted in the sim's own units).
	var lot := TraderProxy.get_lot(resource_type, use,
			_facility.get_inventory_production_rate(resource_type))
	# What can be traded now is read at its own scale, past orders too small to matter to it: a
	# sliver's bid opened an ask for all a nation could spare at the sliver's price, and every other
	# nation read that ask (TRADE_MODEL.md, "Price discovery").
	var depth := MarketProxy.SLIVER_SHARE * lot
	# The least it quotes is the amount that matters, since a gap is its facility's own want. Held to
	# a lot, a gap over the quarter's rest shrank with it and was never quoted, and a facility making
	# most of what it uses went weeks of its trade unbought, its price far above its market's
	# (TRADE_MODEL.md, "Where it stands", the agencies' far goods, traced).
	var least := ThreadsafeGlobal.resource_min_quantities[resource_type]
	if !standing:
		use = 0.0
	var now := _last_interval
	var current_quarter := proxy.ordinal_qtr
	# Settlement delivers a current quarter's position by the quarter's end, so the window holds that
	# time whole and what deliveries draw from it falls out of the target with them.
	var end := maxf(now + window, Utils.get_time_at_ordinal_quarter(current_quarter + 1))
	_windows[resource_type] = TraderProxy.get_foreseen_span(end - now, horizon)
	# What a contract delivers comes from the next interval on, over weeks or quarters, so it is
	# valued at its facility's price over its horizon, about which its curve is given, never at one
	# interval's price (TRADE_MODEL.md, "The facility trader", the price).
	var horizon_price := curve_prices[1]
	# What a bid comes to at its facility is the bid landed with its polity's tariff, so the curve
	# is read there, and a bid stands that much below what its facility would pay.
	var landed := 1.0 + _facility.get_inventory_tariff(resource_type)
	# Its facility's band and how far its market reaches, read once for every price of the
	# resource the plan reads within it: read for each, a nation's trader overran its budget in
	# twice as many intervals.
	var replacement_cost := _facility.get_inventory_replacement_cost(resource_type)
	var realizable_value := _facility.get_inventory_realizable_value(resource_type)
	var source_share := _facility.get_inventory_market_source_share(resource_type)
	var sink_share := _facility.get_inventory_market_sink_share(resource_type)
	var quarter_price := reference_price # the market price, or a later quarter's own
	var sooner_ask := NAN # the lowest ask of another trader's in this quarter or a sooner one
	var sooner_bid := NAN # the highest bid, as sooner_ask
	# Where this trader's own search on each side last quoted, as a later quarter's, in the nearest
	# sooner quarter that has one. A later quarter's stands no further from its facility's price:
	# conceding at its own pace from the market's price, it came to the quarter's turn below where
	# the sooner one had stood unanswered, and the turn started it over from there. What a search
	# concedes to for the quarter delivering now, over its facility's horizon alone, says how short
	# its facility is now, not where a later quarter's sellers answer, and carried from there the
	# agencies paid past three times their market's price more often (TRADE_MODEL.md, "Where it
	# stands", a search holds where it stood).
	var sooner_bid_search := NAN
	var sooner_ask_search := NAN
	var reach := end
	if standing:
		reach = maxf(end, Utils.get_time_at_ordinal_quarter(current_quarter + standing_quarters))
	var quarter := current_quarter
	var start := now
	while start < reach and quarter < current_quarter + TraderProxy.MAX_FORWARD_QUARTERS:
		var quarter_end := Utils.get_time_at_ordinal_quarter(quarter + 1)
		var held := minf(end, quarter_end) - start # its part of the window
		var quarter_span := quarter_end - start # what is left of it
		var key := PackedInt32Array([resource_type, quarter])
		var is_current := quarter == current_quarter
		var opens_in := start - now # until the quarter's delivery begins; nothing in the current
		# A buyer takes all it contracted, and a need contracted at once for a year held a spike
		# of a month's use for all of it. What a quarter holds counts as far as its facility
		# foresees it, but a quarter's position delivers evenly over the quarter's rest, so what is
		# delivering now counts whole, and the next quarter comes to its whole over the quarter
		# before it opens: counted as far as foreseen, the current quarter's contract delivered a
		# third less than its facility wanted as the quarter opened (TRADE_MODEL.md, "Where it
		# stands", what a facility can't get bought, traced).
		var foreseen := held
		if held > 0.0 and !is_current:
			foreseen = (TraderProxy.get_foreseen_span(start + held - now, horizon)
					- TraderProxy.get_foreseen_span(start - now, horizon))
			foreseen += (held - foreseen) * clampf(1.0 - opens_in / quarter_span, 0.0, 1.0)
		start = quarter_end
		quarter += 1
		if held <= 0.0:
			if !standing:
				continue
			# Past the window, where a trader contracting far ahead looks for a lot and its facility
			# foresees nothing, a lot stands where its facility could spare or use one over the
			# quarter, no more than a lot each way, which its gap covers or unwinds as the window
			# reaches the quarter. It stands where its facility's flow over the whole quarter would
			# trade it, and no better for the other side than the market's price, where the trader
			# expects to cover what it sells or resell what it buys, never at a far quarter's own
			# price, which may not have traded since its book opened. An ask stands only where that
			# flow gives its lot at some price on the curve (the lots within the window, below).
			var far_position: PackedFloat64Array = _positions_by_instrument.get(key,
					PackedFloat64Array())
			var far_quantity := far_position[0] if far_position else 0.0
			var far_netted := far_quantity
			if key[1] == current_quarter + 1:
				far_netted += carried
			var far_ask := 0.0
			if (sells and far_quantity >= 0.0 and later_spare * quarter_span >= lot
					and _is_given_on_curve(desired_flows, far_netted - lot, quarter_span)):
				far_ask = lot
			var far_bid := 0.0
			if buys and far_quantity <= 0.0 and use * quarter_span >= lot:
				far_bid = lot
			_ask_searches.erase(key)
			_bid_searches.erase(key)
			if !(far_ask or far_bid):
				continue
			var far_laid_up := far_ask > 0.0 and spare * quarter_span < lot
			var far_bid_flow_price := FacilityProxy.get_market_worth(_get_flow_price(desired_flows,
					curve_prices, far_netted + lot, quarter_span), replacement_cost,
					realizable_value, source_share, sink_share) / landed
			var far_ask_flow_price := FacilityProxy.get_market_worth(_get_flow_price(desired_flows,
					curve_prices, far_netted - lot, quarter_span), replacement_cost,
					realizable_value, source_share, sink_share) + leg
			if reference_price > 0.0:
				far_bid_flow_price = minf(far_bid_flow_price, reference_price)
				far_ask_flow_price = maxf(far_ask_flow_price, reference_price)
			var far_ask_price := maxf(far_ask_flow_price, _get_price_above(far_bid_flow_price))
			if far_laid_up and laid_up_price > far_ask_price:
				far_ask_price = laid_up_price
			var far_bid_price := far_bid_flow_price
			if far_ask:
				far_bid_price = minf(far_bid_price, _get_price_below(far_ask_price))
			_plan_keys.append(key)
			_plan_asks.append(0.0)
			_plan_bids.append(0.0)
			_plan_standing_asks.append(far_ask)
			_plan_standing_bids.append(far_bid)
			_plan_ask_prices.append(far_ask_price)
			_plan_bid_prices.append(far_bid_price)
			_plan_defs.append(def)
			_plan_lots.append(lot)
			continue
		# What a later quarter trades is its own price: priced off the current quarter's, a book a
		# quarter ahead moved no price at all.
		if !is_current:
			var own := market.get_instrument_price(resource_type, key[1], proxy.player_id)
			if own > 0.0:
				quarter_price = own
		# The quarter delivering now is bought from what its facility wants now, a later one from that
		# want moved over its horizon, so that a passing want is not contracted for a year: bought
		# from the want moved over the horizon, what is delivering now came a horizon behind it, half
		# a year at a station (TRADE_MODEL.md, "Where it stands", the far goods' loops inventoried).
		var flows := spot_flows if is_current else desired_flows
		var position: PackedFloat64Array = _positions_by_instrument.get(key, PackedFloat64Array())
		var position_quantity := position[0] if position else 0.0
		# What the buffer holds is its facility's, to come into its stock or to go out for what is
		# owed, counted in the quarter it will come in. Read from the contracts alone, the trade flow
		# missed it, and what waited there was bought again; counted all in the current quarter,
		# what its buffer held back past it was bought short, and at the quarter's end sold off
		# (PRODUCTION_MODEL.md, "The local price: two flows and a stock").
		var netted := position_quantity
		if is_current:
			netted += _past_dues[resource_type] + buffered - carried
		elif key[1] == current_quarter + 1:
			netted += carried
		var step := desired_step if is_current else 0.0
		var must := critical_flow * foreseen
		var quarter_spare := later_spare
		var laid_up_given := laid_up * foreseen # given only past laid_up_price
		if is_current:
			must += critical_step
			quarter_spare = spare
			laid_up_given = 0.0
		# What the market shows of this quarter and the sooner ones is in other traders' quotes: a
		# trader's own bid lifts the price of a quarter no seller offers, and read back as the
		# market's, its bid would climb on itself.
		var others_ask := _get_others_ask(market, key, depth)
		var others_bid := _get_others_bid(market, key, depth)
		if others_ask > 0.0 and !(others_ask >= sooner_ask):
			sooner_ask = others_ask
		if others_bid > 0.0 and !(others_bid <= sooner_bid):
			sooner_bid = others_bid
		# Its facility's own price is the most it would pay or the least it would take, never what
		# it quotes, since a seller takes a bid at the bid's price (TRADE_MODEL.md, "What was
		# tried", the price). For a later quarter its facility's price is what its curve says a lot
		# more of that quarter's flow is worth, within the curve's range, not what its stock sets
		# this week, which would buy months ahead of a passing shortage at the shortage's price. A
		# position it closes trades at the market's price at least, the quarter's own, where trade
		# of real size last moved, so that a buy-back is never held to its facility's
		# (TRADE_MODEL.md, "Where it stands", a nation's month of deep loss).
		var own_price := horizon_price
		if quarter_price > 0.0:
			own_price = maxf(own_price, OWN_PRICE_FLOOR * quarter_price)
		var ask_flow_price := _get_flow_price(flows, curve_prices, netted - lot - step, foreseen)
		var bid_flow_price := _get_flow_price(flows, curve_prices, netted + lot - step, foreseen)
		var bid_reservation := (own_price if is_current else bid_flow_price) / landed
		var ask_reservation := (own_price if is_current else ask_flow_price) + leg
		if quarter_price > 0.0:
			if position_quantity < 0.0:
				bid_reservation = maxf(bid_reservation, quarter_price)
			elif position_quantity > 0.0:
				ask_reservation = minf(ask_reservation, quarter_price)
		# An offer standing now at its scale is what bringing a unit in costs, or letting one go
		# fetches, now, so it takes one within its reservation. Where none stands, it bids no more
		# than its facility's price read within its band, as far as its market reaches, and asks no
		# less, since a unit is worth no more than bringing one in costs nor less than letting one go
		# fetches, as far as the market could supply or take it (PRODUCTION_MODEL.md, "The band, as
		# built"); and so do a port's standing lots. The band is as its facility last published it,
		# up to an interval before: read against an offer standing now, an offer the market had
		# raised a little since was passed over for a week (TRADE_MODEL.md, "Where it stands", the
		# trader's reservation read within its band).
		var bid_ceiling := FacilityProxy.get_market_worth(
				own_price if is_current else bid_flow_price, replacement_cost, realizable_value,
				source_share, sink_share) / landed
		var ask_floor := FacilityProxy.get_market_worth(
				own_price if is_current else ask_flow_price, replacement_cost, realizable_value,
				source_share, sink_share) + leg
		# A quote opens where others trade: at the market price, its last real trade, or a later
		# quarter's own, held within the bid and ask at which other traders' orders there or in a
		# sooner quarter come to a sliver of its lot, the prices a trade at its scale can be made
		# at now; where nothing has traded, at those quotes, and where none stands, at its
		# facility's price (TRADE_MODEL.md, "What was tried", the price moved only by fills). Each
		# quarter wants what its facility's flow would be at the price its quote opens at, the
		# quarter's own, so that a later quarter's price moves what it asks.
		var open := quarter_price if quarter_price > 0.0 else NAN
		if sooner_ask > 0.0 and !(open <= sooner_ask):
			open = sooner_ask
		elif sooner_bid > 0.0 and !(open >= sooner_bid):
			open = sooner_bid
		var bid_open := open if open > 0.0 else bid_ceiling
		var ask_open := open if open > 0.0 else ask_floor
		var bid := maxf(_get_wanted(flows, curve_prices, bid_open * landed, foreseen, step,
				must, laid_up_given, return_cost, buys, sells) - netted, 0.0)
		var ask := 0.0
		if !bid:
			ask = maxf(netted - _get_wanted(flows, curve_prices, ask_open - leg, foreseen,
					step, must, laid_up_given, return_cost, buys, sells), 0.0)
		# A lot its facility's curve gives at no price on it is offered only back, as an exit: quoted
		# at the curve's top, a price at which its facility still wouldn't give it, it was taken by a
		# buyer whose curve takes at every price, and a dormant market's price doubled each round
		# (TRADE_MODEL.md, "Where it stands", a dormant market's price).
		var lot_given := _is_given_on_curve(flows, netted - lot - step, foreseen)
		if !(lot_given or is_current or position_quantity > 0.0):
			ask = 0.0
		var standing_ask := 0.0
		var standing_bid := 0.0
		var lot_laid_up := false # a standing lot past what its plant in service could spare
		# A bid where the facility uses nothing is demand nobody has, which held a good nobody used
		# at whatever its makers last traded it among themselves.
		# Read over the quarter's whole span rather than what its facility foresees of it, as its
		# bounds are, a lot standing sold every later quarter out to all it could spare. A gap short
		# of a lot that a quote of another's within its reservation answers is quoted itself: the
		# lot in its place stood where its facility's curve would trade a whole lot more, under the
		# offers, and a nation's price stood a fifth past its landed ask for want of a few days' use
		# (TRADE_MODEL.md, "Where it stands", a nation's goods past their landed ask, traced).
		if standing:
			if (sells and ask < lot and lot_given
					and position_quantity + quarter_spare * foreseen >= lot
					and !(ask > 0.0 and others_bid >= ask_reservation)):
				standing_ask = lot
				ask = 0.0
				lot_laid_up = position_quantity + spare * foreseen < lot
			if (buys and bid < lot and use * foreseen >= lot
					and !(bid > 0.0 and others_ask <= bid_reservation)):
				standing_bid = lot
				bid = 0.0
		var time_span := maxf(opens_in + horizon, INTERVAL)
		var bid_price := 0.0 # none, where it bids nothing
		var ask_price := 0.0
		var buying := bid > 0.0
		var selling := ask > 0.0
		if buying:
			var search := _get_search(_bid_searches, key, now, time_span, lot, _bids)
			var ceiling := bid_ceiling
			search[2] = minf(search[2], bid_open) if search[2] else bid_open
			if position_quantity < 0.0 and quarter_price > 0.0:
				ceiling = maxf(ceiling, quarter_price)
			var limit := ceiling
			if ceiling > search[2]:
				limit = _concede(search[2], ceiling, (now - search[0]) / search[1])
				if sooner_bid_search > limit:
					limit = minf(sooner_bid_search, ceiling)
					_age_search(search, limit, ceiling, now)
			if !is_current:
				search[4] = limit
			bid_price = limit
			bid = maxf(_get_wanted(flows, curve_prices, limit * landed, foreseen, step, must,
					laid_up_given, return_cost, buys, sells) - netted, 0.0)
			# What is offered within what its facility would pay it takes at the offers' prices, as
			# far as its facility's curve wants there, and what they leave of its want rests where
			# its search stands. Quoted at its search alone, it wanted what the curve wanted there,
			# under a lot past an offer that would have filled it, and bid nothing (TRADE_MODEL.md,
			# "Where it stands", what a facility can't get bought, traced); quoted at an offer under
			# its search, what a port's lot left of a nation's want rested at the lot's price
			# ("Where it stands", a buyer takes the offers). With one quote an instrument, the
			# offers past its search it takes up to the last its curve wants past what the cheaper
			# ones give, at that one's price, and what they leave rests there: taking the lowest
			# alone, it left the rest untaken for weeks ("Where it stands", a nation's goods past
			# their landed ask, traced).
			if others_ask > 0.0 and others_ask <= bid_reservation:
				var wanted_there := maxf(_get_wanted(flows, curve_prices, others_ask * landed,
						foreseen, step, must, laid_up_given, return_cost, buys, sells) - netted, 0.0)
				var take_price := others_ask
				var taken := wanted_there
				var offered := market.get_instrument_ask_depth(resource_type, key[1],
						proxy.player_id, others_ask, proxy.trader_id)
				for _order in MarketProxy.QUOTE_DEPTH:
					if !(offered < taken):
						break
					var next_ask := market.get_instrument_ask_price(resource_type, key[1],
							proxy.player_id, offered + depth, proxy.trader_id)
					if !(next_ask <= bid_reservation):
						break
					var wanted_next := maxf(_get_wanted(flows, curve_prices, next_ask * landed,
							foreseen, step, must, laid_up_given, return_cost, buys, sells) - netted,
							0.0)
					if !(wanted_next > offered):
						break
					take_price = next_ask
					taken = wanted_next
					offered = market.get_instrument_ask_depth(resource_type, key[1],
							proxy.player_id, next_ask, proxy.trader_id)
				if take_price >= limit:
					bid_price = take_price
					bid = taken
				else:
					offered = market.get_instrument_ask_depth(resource_type, key[1],
							proxy.player_id, limit, proxy.trader_id)
					bid = maxf(minf(maxf(offered, least), wanted_there), bid)
		else:
			_hold_search(_bid_searches, key, elapsed, lot, _bids, selling)
		if _bid_searches.has(key) and _bid_searches[key][4] > 0.0:
			sooner_bid_search = _bid_searches[key][4]
		if selling:
			var search := _get_search(_ask_searches, key, now, time_span, lot, _asks)
			var floor_price := ask_floor
			search[2] = maxf(search[2], ask_open)
			if position_quantity > 0.0 and quarter_price > 0.0:
				floor_price = minf(floor_price, quarter_price)
			var limit := floor_price
			if floor_price < search[2]:
				limit = _concede(search[2], floor_price, (now - search[0]) / search[1])
				if sooner_ask_search < limit:
					limit = maxf(sooner_ask_search, floor_price)
					_age_search(search, limit, floor_price, now)
			if !is_current:
				search[4] = limit
			ask_price = limit
			ask = maxf(netted - _get_wanted(flows, curve_prices, limit - leg, foreseen, step,
					must, laid_up_given, return_cost, buys, sells), 0.0)
			# What is bid within what its facility would take it gives at the bids' prices, as a bid
			# takes what is offered, and what they leave rests where its search stands.
			if others_bid > 0.0 and others_bid >= ask_reservation:
				var given_there := maxf(netted - _get_wanted(flows, curve_prices, others_bid - leg,
						foreseen, step, must, laid_up_given, return_cost, buys, sells), 0.0)
				var take_price := others_bid
				var taken := given_there
				var wanted := market.get_instrument_bid_depth(resource_type, key[1],
						proxy.player_id, others_bid, proxy.trader_id)
				for _order in MarketProxy.QUOTE_DEPTH:
					if !(wanted < taken):
						break
					var next_bid := market.get_instrument_bid_price(resource_type, key[1],
							proxy.player_id, wanted + depth, proxy.trader_id)
					if !(next_bid >= ask_reservation):
						break
					var given_next := maxf(netted - _get_wanted(flows, curve_prices, next_bid - leg,
							foreseen, step, must, laid_up_given, return_cost, buys, sells), 0.0)
					if !(given_next > wanted):
						break
					take_price = next_bid
					taken = given_next
					wanted = market.get_instrument_bid_depth(resource_type, key[1],
							proxy.player_id, next_bid, proxy.trader_id)
				if take_price <= limit:
					ask_price = take_price
					ask = taken
				else:
					wanted = market.get_instrument_bid_depth(resource_type, key[1],
							proxy.player_id, limit, proxy.trader_id)
					ask = maxf(minf(maxf(wanted, least), given_there), ask)
		else:
			_hold_search(_ask_searches, key, elapsed, lot, _asks, buying)
		if _ask_searches.has(key) and _ask_searches[key][4] > 0.0:
			sooner_ask_search = _ask_searches[key][4]
		# Quoted off the reference alone, a market whose traders' gaps had closed held its last
		# trade's price while every facility's own moved away from it. A port's lot stands where its
		# own plan would trade that lot, read off its facility's curve: stood between the market's
		# price and its facility's local price, which its last fill had moved, the next lot filled
		# on the other side, every other interval where nothing stores the resource (TRADE_MODEL.md,
		# "Ports, as built"). A standing quote stays clear of the trader's own on the other side,
		# which wouldn't trade.
		if standing_ask or standing_bid:
			# a later quarter's reservation is the price its lot is read at already
			var lot_ask_price := ask_floor
			var lot_bid_price := bid_ceiling
			if is_current:
				lot_ask_price = FacilityProxy.get_market_worth(ask_flow_price, replacement_cost,
						realizable_value, source_share, sink_share) + leg
				lot_bid_price = FacilityProxy.get_market_worth(bid_flow_price, replacement_cost,
						realizable_value, source_share, sink_share) / landed
			if standing_ask:
				ask_price = maxf(lot_ask_price,
						_get_price_above(bid_price if bid else lot_bid_price))
				if lot_laid_up and laid_up_price > ask_price:
					ask_price = laid_up_price
			if standing_bid:
				bid_price = lot_bid_price
				if ask or standing_ask:
					bid_price = minf(bid_price, _get_price_below(ask_price))
		_plan_keys.append(key)
		_plan_asks.append(ask)
		_plan_bids.append(bid)
		_plan_standing_asks.append(standing_ask)
		_plan_standing_bids.append(standing_bid)
		_plan_ask_prices.append(ask_price)
		_plan_bid_prices.append(bid_price)
		_plan_defs.append(def)
		_plan_lots.append(least)


## Cuts this interval's planned standing bids, the lots a two-sided posture keeps standing past what
## its facility's gaps ask for, in proportion so that what the trader commits, its open positions
## net (longs to pay less shorts to be paid) and the bids, stays within its posture's
## [code]credit_share[/code] of its facility's credit (see [member FacilityProxy.credit]). The bids
## its gaps ask for are never cut: they are its facility's own flow, which its budgets bound
## (FINANCIAL_MODEL.md, "Credit"; TRADE_MODEL.md, "The facility trader", bounds).
func _bound_commitments(posture_def: Dictionary) -> void:
	var payable := 0.0
	for key in _positions_by_instrument:
		var position := _positions_by_instrument[key]
		payable += position[0] * position[1]
	var bid_value := 0.0
	var standing_value := 0.0
	for i in _plan_keys.size():
		bid_value += _plan_bids[i] * _plan_bid_prices[i]
		standing_value += _plan_standing_bids[i] * _plan_bid_prices[i]
	if !(standing_value > 0.0):
		return
	var credit_share: float = posture_def.get(&"credit_share", CREDIT_SHARE)
	var room := credit_share * _facility.credit - payable - bid_value
	if standing_value <= room:
		return
	var standing_share := clampf(room / standing_value, 0.0, 1.0)
	for i in _plan_keys.size():
		_plan_standing_bids[i] *= standing_share


## Places this interval's planned quotes, each side re-quoted only where it drifted past its def's
## tolerances, and cancels every order resting on an instrument the plan doesn't cover. A quarter's
## gap wants one side only, so the other side's order, if any, is cancelled with it unless a
## two-sided posture keeps a quote standing there.
func _place_quotes() -> void:
	for i in _plan_keys.size():
		var key := _plan_keys[i]
		var def := _plan_defs[i]
		var min_lot := _plan_lots[i]
		var price_tol: float = def.get(&"price_tol", PRICE_TOLERANCE)
		var qty_tol: float = def.get(&"qty_tol", QTY_TOLERANCE)
		_maintain_ask(key, _plan_asks[i] + _plan_standing_asks[i], _plan_ask_prices[i], min_lot,
				price_tol, qty_tol)
		var bid_quantity := _plan_bids[i] + _plan_standing_bids[i]
		var bid_price := _plan_bid_prices[i]
		var bid_price_tol := price_tol
		if _asks.has(key):
			# An ask kept within its tolerance can stand below the price planned for it, and a bid
			# of its own at or above it would stand crossed with it, never matched (TRADE_MODEL.md,
			# "A trader crossing itself").
			var ask_price := _asks[key][1]
			bid_price = minf(bid_price, _get_price_below(ask_price))
			if _bids.has(key) and _bids[key][1] >= ask_price:
				bid_price_tol = 0.0
		_maintain_bid(key, bid_quantity, bid_price, min_lot, bid_price_tol, qty_tol)
		_mark_searches(key)
		_planned[key] = true
	_cancel_unplanned()


# ******************************* AI / PROXY API ******************************
# Call on proxy thread.

## Adds, replaces, or cancels a sell (ask) order. See [method
## TraderProxy.set_ask] for instrument composition and params, including
## [param market_id] (the market at the delivery locus). This method
## updates AI ask memory on the outgoing call. Rejects if specified
## ordinal_quarter < proxy.ordinal_qtr (proxy would reject if it went through
## here).
func _set_ask(instrument: PackedInt32Array, quantity: float, price: float,
		delivery_market_id: int) -> void:
	if instrument[1] < proxy.ordinal_qtr:
		return
	var mem_key := instrument.duplicate() # facility: 2-element [resource, quarter]
	if _key_width == 3: # transport: append the delivery locus (see _key_width)
		mem_key.append(_market_locus_id(delivery_market_id))
	if quantity > 0.0:
		var ask: PackedFloat64Array
		if _asks.has(mem_key):
			ask = _asks[mem_key]
		else:
			ask.resize(2)
			_asks[mem_key] = ask
		ask[0] = quantity
		ask[1] = price
	else:
		_asks.erase(mem_key)
	proxy.set_ask(instrument, quantity, price, delivery_market_id)


## Adds, replaces, or cancels a buy (bid) order. See [method
## TraderProxy.set_bid] for instrument composition and params, including
## [param market_id] (the market at the delivery locus). This method
## updates AI bid memory on the outgoing call. Rejects if specified
## ordinal_quarter < proxy.ordinal_qtr (proxy would reject if it went through
## here).
func _set_bid(instrument: PackedInt32Array, quantity: float, price: float,
		delivery_market_id: int) -> void:
	if instrument[1] < proxy.ordinal_qtr:
		return
	var mem_key := instrument.duplicate() # facility: 2-element [resource, quarter]
	if _key_width == 3: # transport: append the delivery locus (see _key_width)
		mem_key.append(_market_locus_id(delivery_market_id))
	if quantity > 0.0:
		var bid: PackedFloat64Array
		if _bids.has(mem_key):
			bid = _bids[mem_key]
		else:
			bid.resize(2)
			_bids[mem_key] = bid
		bid[0] = quantity
		bid[1] = price
	else:
		_bids.erase(mem_key)
	proxy.set_bid(instrument, quantity, price, delivery_market_id)


# ****************************** INTERNAL LOGIC *******************************

## Brings our resting ask for [param instrument] in line with the desired quantity
## and price under SET semantics: a want of nothing or below [param min_lot] clears any
## resting ask (the 0-set is sent only when memory holds one); otherwise posts if absent,
## or re-quotes on material divergence (see [method _is_quote_stale]). The delivery
## market is resolved per resource (see [method _delivery_market_id]).
func _maintain_ask(instrument: PackedInt32Array,
		want_quantity: float, want_price: float, min_lot: float, price_tol: float, qty_tol: float
		) -> void:
	if !_is_quote_stale(_asks, instrument, want_quantity, want_price, min_lot, price_tol,
			qty_tol):
		return
	_set_ask(instrument, want_quantity if want_quantity >= min_lot else 0.0, want_price,
			_delivery_market_id(instrument[0]))


## Bid counterpart of [method _maintain_ask].
func _maintain_bid(instrument: PackedInt32Array,
		want_quantity: float, want_price: float, min_lot: float, price_tol: float, qty_tol: float
		) -> void:
	if !_is_quote_stale(_bids, instrument, want_quantity, want_price, min_lot, price_tol,
			qty_tol):
		return
	_set_bid(instrument, want_quantity if want_quantity >= min_lot else 0.0, want_price,
			_delivery_market_id(instrument[0]))


## True when our resting order in [param orders] ([member _asks] or [member _bids]) for
## [param instrument] is out of line with the desired quantity and price: one rests
## against a want of nothing or below [param min_lot], none rests for a real want, or the
## resting order has drifted past the tolerances (see [method _needs_requote]).
func _is_quote_stale(orders: Dictionary[PackedInt32Array, PackedFloat64Array],
		instrument: PackedInt32Array, want_quantity: float, want_price: float, min_lot: float,
		price_tol: float, qty_tol: float) -> bool:
	if !(want_quantity > 0.0) or want_quantity < min_lot:
		return orders.has(instrument)
	if !orders.has(instrument):
		return true
	var have := orders[instrument]
	return _needs_requote(have[0], have[1], want_quantity, want_price, price_tol, qty_tol)


# Resolves which market an order for [param resource_type] routes to: the cyber market
# for a cyber resource, else this facility trader's home locus market.
func _delivery_market_id(resource_type: int) -> int:
	return _cyber_market_id if _cyber_resource[resource_type] else proxy.market_id


# Resolves the delivery locus of [param market_id], for a transport trader's 3-element
# order key (see _key_width). Not called on the facility path (_key_width == 2).
func _market_locus_id(market_id: int) -> int:
	var market_proxy: MarketProxy = Proxy.proxy_bus.market_proxies[market_id]
	assert(market_proxy and market_proxy.locus, "delivery market/locus not resolved")
	return market_proxy.locus.locus_id


# The price at which its facility's desired flow over [param span] comes to [param quantity], read
# off [param desired_flows] at [param curve_prices] within the curve's range.
static func _get_flow_price(desired_flows: PackedFloat64Array, curve_prices: PackedFloat64Array,
		quantity: float, span: float) -> float:
	return FacilityProxy.get_curve_price(desired_flows, curve_prices, quantity / maxf(span, 1.0))


# Whether its facility's desired flow over [param span] comes to [param quantity] at some price on
# [param desired_flows]' curve, rather than past its top, where [method _get_flow_price] reads the
# top for a quantity its facility gives at no price on the curve.
static func _is_given_on_curve(desired_flows: PackedFloat64Array, quantity: float,
		span: float) -> bool:
	return quantity / maxf(span, 1.0) >= desired_flows[FacilityProxy.N_CURVE_POINTS - 1]


# What its facility wants over [param foreseen] of a quarter at [param price], read off
# [param desired_flows] at [param curve_prices], and [param step] besides, held to the sides
# [param buys] and [param sells], to what it must take, [param must], where it buys, and to what it
# could give: what [param must] leaves, and [param laid_up] besides where [param price] pays past
# what bringing its laid-up plant back costs, [param return_cost]. A quantity, negative for what it
# would give.
static func _get_wanted(desired_flows: PackedFloat64Array, curve_prices: PackedFloat64Array,
		price: float, foreseen: float, step: float, must: float, laid_up: float,
		return_cost: float, buys: bool, sells: bool) -> float:
	var wanted := FacilityProxy.get_curve_value(desired_flows, curve_prices, price) * foreseen + step
	if !buys:
		wanted = minf(wanted, 0.0)
	if !sells:
		wanted = maxf(wanted, 0.0)
	var given := minf(must, 0.0)
	if price >= return_cost:
		given = minf(must - laid_up, 0.0)
	wanted = maxf(wanted, given) # gives no more than its facility could
	if buys:
		wanted = maxf(wanted, must) # takes at least what its facility must
	return wanted


# The ask at which other traders' asks resting on the instrument of [param key], lowest first,
# come to [param depth], or NAN where they come to less.
func _get_others_ask(market: MarketProxy, key: PackedInt32Array, depth: float) -> float:
	return market.get_instrument_ask_price(key[0], key[1], proxy.player_id, depth,
			proxy.trader_id)


# The bid at which other traders' bids resting on the instrument of [param key], highest first,
# come to [param depth], read as [method _get_others_ask] reads the ask.
func _get_others_bid(market: MarketProxy, key: PackedInt32Array, depth: float) -> float:
	return market.get_instrument_bid_price(key[0], key[1], proxy.player_id, depth,
			proxy.trader_id)


# The search for a quote on [param key] in [param searches], opened at [param now] with
# [param time_span] to run where none is open, or anew where the market answered the last quote
# (see [method _is_answered]; [param orders] is [member _bids] or [member _asks]). Its start price
# is the caller's to set, 0.0 in a search just opened, and so is the price it quotes at.
func _get_search(searches: Dictionary[PackedInt32Array, PackedFloat64Array],
		key: PackedInt32Array, now: float, time_span: float, lot: float,
		orders: Dictionary[PackedInt32Array, PackedFloat64Array]) -> PackedFloat64Array:
	if searches.has(key) and !_is_answered(searches[key], key, lot, orders):
		return searches[key]
	var search := PackedFloat64Array([now, time_span, 0.0, 0.0, 0.0])
	searches[key] = search
	return search


# Holds the search on [param key] in [param searches] where its want stands closed, its clock
# stopped for the [param elapsed] since the last interval so that it resumes where it stood; ends
# it where the market answered its quote, as [method _get_search] reads it, or where [param ends],
# the trader's gap there turned to the other side. Ended there, a search started over at the
# market's price each time its want lapsed (TRADE_MODEL.md, "Where it stands", a search holds
# where it stood).
func _hold_search(searches: Dictionary[PackedInt32Array, PackedFloat64Array],
		key: PackedInt32Array, elapsed: float, lot: float,
		orders: Dictionary[PackedInt32Array, PackedFloat64Array], ends: bool) -> void:
	if !searches.has(key):
		return
	var search := searches[key]
	if ends or _is_answered(search, key, lot, orders):
		searches.erase(key)
		return
	search[0] += elapsed # in-place write-back


# True where the market answered the quote [param search] left resting on [param key] since it
# last quoted: filled a lot or more of it, or all of it, so that no order of it rests in
# [param orders].
func _is_answered(search: PackedFloat64Array, key: PackedInt32Array, lot: float,
		orders: Dictionary[PackedInt32Array, PackedFloat64Array]) -> bool:
	# What the market filled of the order the quote left resting: read off the position, it was
	# netted of what settlement delivered, and a buyer topping up what was delivered each week was
	# never answered while its search conceded on past the offers that filled it (TRADE_MODEL.md,
	# "Where it stands", a bid under an ask within its reservation, traced).
	var resting := orders[key][0] if orders.has(key) else 0.0
	var filled := search[3] - resting
	return filled > 0.0 and (filled >= lot or !(resting > 0.0))


# Sets [param search]'s clock back as far as conceding from its start price to [param price], on
# its way toward [param reservation], takes it, so that it concedes on from there.
static func _age_search(search: PackedFloat64Array, price: float, reservation: float,
		now: float) -> void:
	var share := log(price / search[2]) / log(reservation / search[2])
	if share > 0.0:
		search[0] = now - minf(share, 1.0) * search[1]


# Marks in each open search on [param key] what its quote left resting, from which
# [method _get_search] reads what the market filled of it by the next interval.
func _mark_searches(key: PackedInt32Array) -> void:
	if _bid_searches.has(key):
		var search := _bid_searches[key]
		search[3] = _bids[key][0] if _bids.has(key) else 0.0 # in-place write-back
	if _ask_searches.has(key):
		var search := _ask_searches[key]
		search[3] = _asks[key][0] if _asks.has(key) else 0.0


# The price a search that started at [param start_price] has conceded to, [param share] of its
# way toward [param reservation] in ratio.
static func _concede(start_price: float, reservation: float, share: float) -> float:
	return start_price * pow(reservation / start_price, clampf(share, 0.0, 1.0))


# The nearest price below [param price], where a trader's own bid stands clear of its own ask.
static func _get_price_below(price: float) -> float:
	return price * (1.0 - PRICE_STEP)


# The nearest price above [param price], where a trader's own ask stands clear of its own bid.
static func _get_price_above(price: float) -> float:
	return price * (1.0 + PRICE_STEP)


# The market purges old-quarter resting orders at rollover without echoes; drop
# matching memory by the same rule so stale entries can't satisfy _maintain_*
# lookups (which would suppress fresh front-quarter quotes).
func _drop_expired_memory() -> void:
	var current_qtr := proxy.ordinal_qtr
	for key in _asks:
		if key[1] < current_qtr:
			_expired_keys.append(key)
	for key in _bids:
		if key[1] < current_qtr:
			_expired_keys.append(key)
	for key in _ask_searches:
		if key[1] < current_qtr:
			_expired_keys.append(key)
	for key in _bid_searches:
		if key[1] < current_qtr:
			_expired_keys.append(key)
	for key in _expired_keys: # duplicates fine; erase is idempotent
		_asks.erase(key)
		_bids.erase(key)
		_ask_searches.erase(key)
		_bid_searches.erase(key)
	_expired_keys.clear()


# Empties the last interval's plan.
func _clear_plan() -> void:
	_plan_keys.clear()
	_plan_asks.clear()
	_plan_bids.clear()
	_plan_standing_asks.clear()
	_plan_standing_bids.clear()
	_plan_ask_prices.clear()
	_plan_bid_prices.clear()
	_plan_defs.clear()
	_plan_lots.clear()
	_planned.clear()


# Cancels every order resting on an instrument this interval's plan doesn't cover, and ends its
# searches: a resource no longer traded, a quarter the window has left, a strategy that dropped a
# side. A search left open there would resume months later conceded all the way to its facility's
# price.
func _cancel_unplanned() -> void:
	for key in _asks: # collect-then-act; _set_* mutates the dicts
		if !_planned.has(key):
			_expired_keys.append(key)
	for key in _bids:
		if !_planned.has(key):
			_expired_keys.append(key)
	for key in _ask_searches:
		if !_planned.has(key):
			_expired_keys.append(key)
	for key in _bid_searches:
		if !_planned.has(key):
			_expired_keys.append(key)
	for key in _expired_keys: # duplicates fine; the has() checks make this idempotent
		var market_id := _delivery_market_id(key[0])
		if _asks.has(key):
			_set_ask(key, 0.0, 0.0, market_id) # a cancel takes no price
		if _bids.has(key):
			_set_bid(key, 0.0, 0.0, market_id)
		_ask_searches.erase(key)
		_bid_searches.erase(key)
	_expired_keys.clear()


## True when a standing order's price or quantity has drifted from the desired values by more
## than [param price_tol] / [param qty_tol] (see [constant PRICE_TOLERANCE] and
## [constant QTY_TOLERANCE]).
func _needs_requote(have_quantity: float, have_price: float, want_quantity: float,
		want_price: float, price_tol: float, qty_tol: float) -> bool:
	if have_price <= 0.0 or have_quantity <= 0.0:
		return true
	if absf((want_price - have_price) / have_price) > price_tol:
		return true
	if absf((want_quantity - have_quantity) / have_quantity) > qty_tol:
		return true
	return false


# ********************************* LISTENERS *********************************

## Translates a facility resource strategy into this trader's per-resource strategy.
## The trader consumes facility intent here (and in the init re-sync) and nowhere
## else — never facility identity such as port.
func _trader_strategy_for_facility(facility_strategy: int) -> int:
	const PRIMARY_PRODUCT := FacilityBaseAI.FacilityResourceStrategies.PRIMARY_PRODUCT
	const SECONDARY_PRODUCT := FacilityBaseAI.FacilityResourceStrategies.SECONDARY_PRODUCT
	const COPRODUCT := FacilityBaseAI.FacilityResourceStrategies.COPRODUCT
	const BYPRODUCT := FacilityBaseAI.FacilityResourceStrategies.BYPRODUCT
	const CRITICAL_INPUT := FacilityBaseAI.FacilityResourceStrategies.CRITICAL_INPUT
	const ROUTINE_INPUT := FacilityBaseAI.FacilityResourceStrategies.ROUTINE_INPUT
	const CONSUMABLE := FacilityBaseAI.FacilityResourceStrategies.CONSUMABLE
	const CLOSED_LOOP_INTERMEDIATE := FacilityBaseAI.FacilityResourceStrategies.CLOSED_LOOP_INTERMEDIATE
	const STRATEGIC_RESERVE := FacilityBaseAI.FacilityResourceStrategies.STRATEGIC_RESERVE
	const PHASE_OUT := FacilityBaseAI.FacilityResourceStrategies.PHASE_OUT
	match facility_strategy:
		PRIMARY_PRODUCT, SECONDARY_PRODUCT, COPRODUCT, BYPRODUCT:
			return ResourceStrategies.EXPORT_FOCUS
		CRITICAL_INPUT, ROUTINE_INPUT, CONSUMABLE:
			return ResourceStrategies.IMPORT_PRIORITY
		STRATEGIC_RESERVE:
			return ResourceStrategies.STRATEGIC_RESERVE
		PHASE_OUT:
			return ResourceStrategies.WIND_DOWN
		CLOSED_LOOP_INTERMEDIATE:
			return ResourceStrategies.AUTARKIC
	return ResourceStrategies.NEUTRAL


func _on_facility_trader_strategy_changed(strategy_id: int) -> void:
	trader_strategy = strategy_id


func _on_facility_resource_strategy_changed(resource_type: int, strategy_id: int) -> void:
	resource_strategies[resource_type] = _trader_strategy_for_facility(strategy_id)


# Mirrors the trader's ask/bid at the market (carried in every notification) into order memory,
# keyed at this trader's width (2-element instrument for a facility, 3-element with the
# delivery locus for a transport — see _key_width). The locus-less position view
# (_positions_by_instrument) is a facility convenience; a transport reads proxy.positions
# directly, so it is maintained only when _facility is set.
func _on_positions_changed(position_key: PackedInt32Array, value: PackedFloat64Array,
		ask: PackedFloat64Array, bid: PackedFloat64Array) -> void:
	var order_key := position_key.slice(0, _key_width)
	if _facility:
		if value:
			_positions_by_instrument[order_key] = value
		else:
			_positions_by_instrument.erase(order_key)
	if ask:
		_asks[order_key] = ask
	else:
		_asks.erase(order_key)
	if bid:
		_bids[order_key] = bid
	else:
		_bids.erase(order_key)
