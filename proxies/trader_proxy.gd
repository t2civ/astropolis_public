# trader_proxy.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
@abstract
class_name TraderProxy
extends Proxy

## [TraderProxy] buys and sells resources for a specific [FacilityProxy].
##
## A trader is paired 1-to-1 with a facility and trades on its behalf via the
## [MarketProxy] at the facility's locus.
##
## To modify AI, see [BaseAI] and the [code]*_base_ai.gd[/code] files.
##
## WARNING: Lives on the proxy thread. Containers and many methods are not
## threadsafe; accessing non-container properties is safe.


## Emitted when a position changes. [param position_key] is the 3-element
## key [resource_type, ordinal_quarter, locus_id] (the delivery locus). [param value] is
## the resulting position [signed_quantity, price] (empty if the position cleared); the
## quantity sign gives the side (+ long, − short). [param ask] and [param bid] are the
## trader's outstanding ask and bid [quantity, price] for this instrument; an empty array
## is a cleared ask or bid.
signal positions_changed(position_key: PackedInt32Array, value: PackedFloat64Array,
		ask: PackedFloat64Array, bid: PackedFloat64Array)


## Upper bound on forward orders: [method set_ask] / [method set_bid] accept
## instrument ordinal quarters in [code][ordinal_qtr, ordinal_qtr +
## MAX_FORWARD_QUARTERS)[/code]; a call outside the range is a no-op.
const MAX_FORWARD_QUARTERS := 40
## How many of its facility's time horizons ahead a trader contracts, unless its resource strategy
## overrides it: about a year for a facility on Earth, further for one resupplied seldom, as far as
## [constant MAX_FORWARD_QUARTERS] reaches. The current quarter is always held whole. A facility's
## desired rate spreads what its buildouts have left to buy over this span, so a trader that
## contracts further ahead at that rate buys more than they need.
const CONTRACT_HORIZONS := 12.0


var trader_id := -1  ## Index in [member ProxyBus.trader_proxies].
var player_id := -1  ## [member PlayerProxy.player_id] of the owning facility's player.
var facility_id := -1  ## [member FacilityProxy.facility_id] of [member facility].
var market_id := -1  ## [member MarketProxy.market_id] of [member market].

# *****************************************************************************
# persisted

var facility: FacilityProxy  ## Owning [FacilityProxy]. Immutable after init.
var market: MarketProxy  ## Lives on markets thread!

# *****************************************************************************

## Positions indexed by the 3-element position key [resource_type,
## ordinal_quarter, locus_id] (the delivery locus). Values are [signed_quantity, price];
## the quantity sign gives the side (+ long / pick up at the locus, − short / drop
## off).
var positions: Dictionary[PackedInt32Array, PackedFloat64Array] = {}


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _init() -> void:
	super()


func _clear_for_destruction() -> void:
	# Breaks the FacilityProxy.trader ↔ TraderProxy.facility 2-cycle.
	facility = null
	market = null


# ********************************** STATIC ***********************************

## How much of the span from now to [param ahead] a facility with time horizon [param horizon]
## foresees: all of it within the horizon, and past it each moment the horizon over the time ahead.
## A trader contracts a quarter for what its facility foresees of it.
static func get_foreseen_span(ahead: float, horizon: float) -> float:
	if !(horizon > 0.0) or ahead <= horizon:
		return ahead
	return horizon * (1.0 + log(ahead / horizon))


## Returns what a facility that uses [param use] and makes [param made] of a resource moves of it
## in an [constant Proxy.INTERVAL].
static func get_interval_flow(use: float, made: float) -> float:
	return maxf(maxf(use, made), 0.0) * INTERVAL


## Returns the lot of [param resource_type] of a trader whose facility uses [param use] and makes
## [param made] of it: what its facility moves of it in an interval ([method get_interval_flow]),
## but never less than the least amount of it that matters at the smallest facility
## ([code]min_quantity[/code] in [code]resources.tsv[/code]), so that dust is neither quoted nor read
## as a price. A port's trader places no order smaller, and it is the scale at which any
## trader reads the market's quotes, where an order under [constant MarketProxy.SLIVER_SHARE] of it
## is a sliver (TRADE_MODEL.md, "Lots", and "Price discovery"). Any thread.
static func get_lot(resource_type: int, use: float, made: float) -> float:
	return maxf(get_interval_flow(use, made), ThreadsafeGlobal.resource_min_quantities[resource_type])


# ***************************** THREAD-SAFE READ ******************************

## Returns this trader's [MarketProxy]. Mutable but always exists after init.
func get_market() -> MarketProxy:
	return market


# ******************************** AI METHODS *********************************
# Call on proxy thread.

## Adds, replaces, or cancels this trader's sell (ask) order. [param
## instrument] is composed as [resource_type, ordinal_quarter]; the delivery locus
## is the locus of [param delivery_market_id]. Cancels if [param quantity] is
## 0. Placing an order in a resource with no trade class (see
## [constant FacilityProxy.InventoryFlags.TRADABLE]) is a no-op. [param price], a
## finite price above 0 unless the order cancels, is in the sim's own units, as
## [param quantity] is, which a finite quantity of 0 or more must be (see
## [MarketProxy]). The
## resulting position side (long/short) follows from matching; a trader may hold
## either side at any delivery locus and may flip. The current quarter is the
## near-immediate ("spot") case; later quarters are forward delivery, accepted
## up to (excluding) ordinal_qtr + [constant MAX_FORWARD_QUARTERS]. [param
## delivery_market_id] is the market at the delivery locus; the caller already
## holds it, since it must query that market to see available instruments. The
## market matches the order at its next short interval, up to a day of game time
## later (see [MarketProxy]).
@abstract func set_ask(instrument: PackedInt32Array, quantity: float,
		price: float, delivery_market_id: int) -> void


## Adds, replaces, or cancels this trader's buy (bid) order. See [param
## instrument] composition and params in the ask counterpart [method
## set_ask]. The resulting position side (long/short) follows from
## matching; a trader may hold either side at any delivery locus and may flip.
@abstract func set_bid(instrument: PackedInt32Array, quantity: float,
		price: float, delivery_market_id: int) -> void
