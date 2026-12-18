# market_proxy.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
@abstract
class_name MarketProxy
extends Proxy

## A centrally cleared, physically-settled forward market for one locus (TRADE_MODEL.md).
##
## An instrument is a [resource_type, ordinal_quarter] pair; the delivery locus is implicit (always
## this market's locus). The current quarter is the near-immediate ("spot") case, later quarters
## forward delivery. Each trader holds at most one resting ask and one resting bid per instrument.
## Orders use SET semantics — a new order replaces the resting one, quantity 0 cancels — and never
## expire, though an order for a past quarter is dropped at quarter rollover. Orders wait for the
## market's short interval, up to a day of game time, which places them as their traders last set
## them, in the order they came (TRADE_MODEL.md, "The matching engine").[br][br]
##
## A match moves no goods; it opens or adjusts a [b]position[/b], + long and − short; read positions
## on [TraderProxy] and [LocusProxy]. The short side settles physically, and the market, the central
## counterparty, novates the cash leg (TRADE_MODEL.md, "Positions", "Central clearing and the cash
## leg" and "Physical settlement").[br][br]
##
## Published per-resource values: [b]price[/b] — the market price, the price of the last real trade
## of any quarter, none where nothing has traded (TRADE_MODEL.md, "Price discovery");
## [b]delivered volume[/b] — what its trades delivered over the market's trailing window;
## [b]ask[/b] / [b]bid[/b] — the current-quarter top-of-book. [member instruments] also carries each
## instrument's price and depth for every quarter, and [member price_index] what the market's prices
## are worth against the game's start. What a locus's facilities buy and sell here is their own,
## summed on [LocusProxy] (see [method Proxy.get_operations_bought_rate]).[br][br]
##
## What can be traded now is read at the reader's own scale: a quote's price is where the depth of
## other traders' orders reaches what the reader trades, so that an order too small to matter to it,
## under [constant SLIVER_SHARE] of its scale, passes, and many small orders count by their sum
## ([method get_instrument_ask_price]; TRADE_MODEL.md, "Price discovery").[br][br]
##
## The market counts as the sim does, in its own units ([IVUnits]) and continuously: a quantity in
## sim units, a price in the sim's money, cents ([code]IVUnits.USD[/code] is 100), a sim unit, with
## no tick and no contract size (TRADE_MODEL.md, "Orders: bids and asks"). A getter returns NAN for
## a price where there is none.[br][br]
##
## Under a sanction, a player reads the market as it can trade in it: its getters given the player's
## [param player_id] read the best orders it may take and the price at which each resource moved
## among the traders it may deal with (TRADE_MODEL.md, "Sanctions and the screened book"). With no
## sanction touching the player, and with -1, they read the book's own.[br][br]
##
## The read side: AI and GUI read prices and [member instruments] here, and place or change orders
## via [method TraderProxy.set_ask] / [method TraderProxy.set_bid]. Indexed getters are defensive —
## an out-of-range index returns a safe default (see AI_ARCHITECTURE.md, "Trust the server; guard
## against AI").[br][br]
##
## WARNING: lives on the proxy thread; resizable containers and their methods are not threadsafe,
## non-container properties are safe.


## How many of each side's best orders an instrument's value holds (see [member instruments]): a
## side whose first QUOTE_DEPTH orders but a reader's own come to less than it reads at reads as
## none to it.
const QUOTE_DEPTH := 16
## A quantity under this share of the scale it is read at is a sliver: an order or a trade too small
## to say, at that scale, what can be traded or where the resource moved. A reader's scale is what
## it trades, a trader's its lot ([method TraderProxy.get_lot]); the market price's is the size of
## the trades that carry the market's volume (TRADE_MODEL.md, "Price discovery").
const SLIVER_SHARE := 0.01

var market_id := -1  ## Index into [member ProxyBus.market_proxies].
var locus_id := -1  ## [member LocusProxy.locus_id] of [member locus].
var cyber_market_id := -1  ## [member market_id] of the system cyber market (self if this is it).
## The market's price index: each resource delivered here weighed by its share of what was
## delivered at its price, chained each quarter since the game's start, 1.0 there; so its prices
## over it are in game-start dollars (TRADE_MODEL.md, "The price index, as built").
var price_index := 1.0

# *****************************************************************************
# persisted

var locus: LocusProxy ## Locus this market serves.
var cyber_market: MarketProxy ## The one system-wide cyber market (self if this is it).

# *****************************************************************************

## Each instrument's price and depth, keyed by [resource_type, ordinal_quarter] (delivery at this
## market's locus): the price, the market price for the current quarter and a later quarter's own
## (see [method get_instrument_price]), 0 where it has none; then the best asks, lowest first, and
## the best bids, highest first, [constant QUOTE_DEPTH] of each, each a price, a quantity and its
## trader's id, 0, 0 and -1 past the last. An instrument is present while it has a resting order or
## a price of its own. Server-set; read-only here. WARNING: resizable container maintained on the
## proxy thread — access on the proxy thread only (directly or via the
## [code]get_instrument_*[/code] getters).
var instruments: Dictionary[PackedInt32Array, PackedFloat64Array]

# ************************* VIRTUAL & IMPLEMENTATION **************************

func _clear_for_destruction() -> void:
	locus = null
	cyber_market = null # may be self (the cyber market self-references)


# ***************************** THREAD-SAFE READ ******************************

func has_markets() -> bool:
	return true


func get_market() -> MarketProxy:
	return self

# All threadsafe. Abstract here; the concrete proxy implements.

## Returns the market price of [param type], the price of its last real trade, or NAN where none,
## as the player [param player_id] reads it (see the class doc).
@abstract func get_price(type: int, player_id := -1) -> float


## Returns what the market's trades of [param type] delivered over its trailing window, the shortest
## time horizon of the facilities that trade here, as a rate, each delivery weighed by how far it
## stands from the window's far end: each contract once, however often it changed hands before it
## delivered; nothing where nothing was delivered over it. Read as the player [param player_id] reads
## it, among the traders it may deal with (see the class doc).
@abstract func get_delivered_volume(type: int, player_id := -1) -> float


## Returns the current ask price for [param type], or NAN if no current ask.
@abstract func get_ask_price(type: int) -> float


## Returns the current bid price for [param type], or NAN if no current bid.
@abstract func get_bid_price(type: int) -> float

# Call on proxy thread. Per-instrument reads onto [member instruments]; any quarter >= the current
# one is a legitimate query (an absent instrument reads none). Each reads as the player
# [param player_id] can trade (see the class doc).

## Returns the ask at which [param depth] of the instrument [param type] at [param ordinal_quarter]
## could be bought: the price of the ask at which the asks, lowest first, all but trader
## [param trader_id]'s, come to [param depth], so that a sliver at the top passes and small asks
## count by their sum; NAN where the asks published come to less. With [param depth] 0, the lowest
## ask but the trader's own.
@abstract func get_instrument_ask_price(type: int, ordinal_quarter: int, player_id := -1,
		depth := 0.0, trader_id := -1) -> float


## Returns the quantity at the lowest resting ask for the instrument [param type] at
## [param ordinal_quarter], or 0.0 if no resting ask.
@abstract func get_instrument_ask_quantity(type: int, ordinal_quarter: int,
		player_id := -1) -> float


## Returns how much of the instrument [param type] at [param ordinal_quarter] is asked at
## [param price] or below by all but trader [param trader_id], among the asks published: the
## counterpart of [method get_instrument_ask_price], which reads the price at which they come to a
## quantity.
@abstract func get_instrument_ask_depth(type: int, ordinal_quarter: int, player_id := -1,
		price := 0.0, trader_id := -1) -> float


## Returns the bid at which [param depth] of the instrument [param type] at [param ordinal_quarter]
## could be sold, read as [method get_instrument_ask_price] reads the ask.
@abstract func get_instrument_bid_price(type: int, ordinal_quarter: int, player_id := -1,
		depth := 0.0, trader_id := -1) -> float


## Returns the quantity at the highest resting bid for the instrument [param type] at
## [param ordinal_quarter], or 0.0 if no resting bid.
@abstract func get_instrument_bid_quantity(type: int, ordinal_quarter: int,
		player_id := -1) -> float


## Returns how much of the instrument [param type] at [param ordinal_quarter] is bid at
## [param price] or above, read as [method get_instrument_ask_depth] reads the asks.
@abstract func get_instrument_bid_depth(type: int, ordinal_quarter: int, player_id := -1,
		price := 0.0, trader_id := -1) -> float


## Returns the price of the instrument [param type] at [param ordinal_quarter]: for the current
## quarter [method get_price], and for a later one its own last real trade, its point on the
## forward curve, or where it has none the nearest sooner quarter's, or the market price, as its
## book last changed. NAN where it has none, nor any order (TRADE_MODEL.md, "Price discovery, as
## built").
@abstract func get_instrument_price(type: int, ordinal_quarter: int, player_id := -1) -> float
