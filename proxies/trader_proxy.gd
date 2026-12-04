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
## the resulting position [signed_unit_quantity, unit_price] in trade units (empty if
## the position cleared); the quantity sign gives the side (+ long, − short). [param
## ask] and [param bid] are the trader's outstanding ask and bid [unit_quantity,
## unit_price] in trade units for this instrument; an empty array is a cleared ask or bid.
signal positions_changed(position_key: PackedInt32Array, value: PackedFloat64Array,
		ask: PackedInt64Array, bid: PackedInt64Array)


## Upper bound on forward orders: [method set_ask] / [method set_bid] accept
## instrument ordinal quarters in [code][ordinal_qtr, ordinal_qtr +
## MAX_FORWARD_QUARTERS)[/code]; a call outside the range is a no-op.
const MAX_FORWARD_QUARTERS := 40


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
## ordinal_quarter, locus_id] (the delivery locus). Values are [signed_unit_quantity,
## unit_price] in trade units; the quantity sign gives the side (+ long / pick up at
## the locus, − short / drop off).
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


## Returns, in trade units of [param multiplier] sim units each, what a facility that uses
## [param use] and makes [param made] of a resource, rates in sim units, moves of it in an
## [constant Proxy.INTERVAL]: its trader's lot before its strategy's floor, and the scale at which
## it reads the market's quotes, where an order under [constant MarketProxy.SLIVER_SHARE] of it is
## a sliver (TRADE_MODEL.md, "Price discovery").
static func get_interval_flow(use: float, made: float, multiplier: float) -> float:
	return maxf(maxf(use, made), 0.0) * INTERVAL / multiplier


# ***************************** THREAD-SAFE READ ******************************

## Returns this trader's [MarketProxy]. Mutable but always exists after init.
func get_market() -> MarketProxy:
	return market


# ******************************** AI METHODS *********************************
# Call on proxy thread.

## Adds, replaces, or cancels this trader's sell (ask) order. [param
## instrument] is composed as [resource_type, ordinal_quarter]; the delivery locus
## is the locus of [param delivery_market_id]. Cancels if [param unit_quantity] is
## 0. Placing an order in a resource with no trade class (see
## [constant FacilityProxy.InventoryFlags.TRADABLE]) is a no-op.
## [param unit_quantity] and [param unit_price] are in trade units. The
## resulting position side (long/short) follows from matching; a trader may hold
## either side at any delivery locus and may flip. The current quarter is the
## near-immediate ("spot") case; later quarters are forward delivery, accepted
## up to (excluding) ordinal_qtr + [constant MAX_FORWARD_QUARTERS]. [param
## delivery_market_id] is the market at the delivery locus; the caller already
## holds it, since it must query that market to see available instruments. The
## market matches the order at its next short interval, up to a day of game time
## later (see [MarketProxy]).
@abstract func set_ask(instrument: PackedInt32Array, unit_quantity: int,
		unit_price: int, delivery_market_id: int) -> void


## Adds, replaces, or cancels this trader's buy (bid) order. See [param
## instrument] composition and params in the ask counterpart [method
## set_ask]. The resulting position side (long/short) follows from
## matching; a trader may hold either side at any delivery locus and may flip.
@abstract func set_bid(instrument: PackedInt32Array, unit_quantity: int,
		unit_price: int, delivery_market_id: int) -> void
