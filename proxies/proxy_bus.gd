# proxy_bus.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name ProxyBus
extends RefCounted

## Public registry bus for the proxy thread.
##
## Holds the proxy lookup arrays and the registry signal.


## Emitted on the proxy thread when a new [Proxy] joins the registry.
signal proxy_added(proxy: Proxy)

## Emitted when player ownership changes. Nothing listens to it yet.
# FIXME: _NetworkLobby emits two arguments, a player name and -1.
signal player_owner_changed(fixme: Variant)


# Class-level config (set by preinitializer; no bus instance required).
static var verbose := false ## Enable verbose proxy logging.
static var verbose2 := false ## Enable extra-verbose proxy logging.


# ProxyServer maintains (cleared at procedural teardown).
var proxies: Array[Proxy] ## All [Proxy] instances indexed by proxy_id; nulls possible.
var proxies_by_name: Dictionary[StringName, Proxy] ## All proxies keyed by name.
var facility_proxies: Array[FacilityProxy] ## [FacilityProxy]s indexed by facility_id; nulls possible.
var locus_proxies: Array[LocusProxy] ## [LocusProxy]s indexed by locus_id; nulls possible.
var player_proxies: Array[PlayerProxy] ## [PlayerProxy]s indexed by player_id; no nulls.
var join_proxies: Array[JoinProxy] ## [JoinProxy]s indexed by join_id; nulls possible.
var trader_proxies: Array[TraderProxy] ## [TraderProxy]s indexed by trader_id; nulls possible.
var market_proxies: Array[MarketProxy] ## [MarketProxy]s indexed by market_id; nulls possible.
var credit_market := CreditMarket.new() ## The credit market as of its last step.

# ProxyServer maintains these AI registries too (proxies never touch them; an AI
# finds a related AI here by entity id).
var player_ais: Array[PlayerBaseAI] ## [PlayerBaseAI]s indexed by player_id; no nulls.
var facility_ais: Array[FacilityBaseAI] ## [FacilityBaseAI]s indexed by facility_id; nulls possible.
var trader_ais: Array[TraderBaseAI] ## [TraderBaseAI]s indexed by trader_id; nulls possible.
