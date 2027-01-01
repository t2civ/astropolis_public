# player_proxy.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
@abstract
class_name PlayerProxy
extends Proxy

## [PlayerProxy] represents a polity, faction, or sub-entity that owns
## [FacilityProxy]s.
##
## Server-side Player aggregates component data from facilities and pushes
## changes to PlayerProxy. Players are never removed during a game; an "alive"
## player is one with [member has_facilities] true.
##
## To modify AI, see [BaseAI] and the [code]*_base_ai.gd[/code] files.
##
## WARNING: Lives on the proxy thread. Containers and many methods are not
## threadsafe; accessing non-container properties is safe.


## The directions of trade a sanction bars, bits of an element of [member sanctions].
enum SanctionFlags {
	SANCTION_EXPORTS = 1, ## What the sanctioning player sells its target.
	SANCTION_IMPORTS = 1 << 1, ## What the sanctioning player buys from its target.
}

## The taxes a polity's AI and player set, each a rate a year and a threshold, a share of its
## residents' mean wealth (FINANCIAL_MODEL.md, "A government's taxes and transfers").
enum Taxes {
	TAX_WEALTH, ## On what each decile holds past the threshold.
	TAX_REVERSE, ## Paid to each decile holding short of the threshold, out of the transfers.
}


# public read-only
var player_id := -1 ## Index into [member ProxyBus.player_proxies].
var player_class := -1 ## Player class index ([code]PlayerClasses[/code] enum).
var homeworld := "" ## Name of this player's homeworld locus.
## A polity's taxes (FINANCIAL_MODEL.md, "Taxes"): its corporate tax, a share of its facilities'
## private operating income; its income tax on wages, the payroll tax, a share of the wages they
## pay, and on the interest and the dividends its residents are paid; its wealth tax, a share a year
## of what its residents hold past [member wealth_tax_threshold], a share of their mean wealth; and
## its reverse tax, a share a year of what they hold short of [member reverse_tax_threshold], paid
## them out of its transfers. Its agencies' and companies' facilities pay its rates. Its wealth and
## reverse taxes are its AI's and its player's: use [method set_tax].
var corporate_tax_rate := 0.0
var payroll_tax_rate := 0.0 ## See [member corporate_tax_rate].
var interest_tax_rate := 0.0 ## See [member corporate_tax_rate].
var dividend_tax_rate := 0.0 ## See [member corporate_tax_rate].
var wealth_tax_rate := 0.0 ## See [member corporate_tax_rate].
var wealth_tax_threshold := 0.0 ## See [member corporate_tax_rate].
var reverse_tax_rate := 0.0 ## See [member corporate_tax_rate].
var reverse_tax_threshold := 0.0 ## See [member corporate_tax_rate].
## True if a human plays this player, as set when the game started; only a playable player may be.
## Its AI still runs, and sets whatever its human leaves on auto. Whether this machine's human
## plays it is [method is_local_human].
var human := false
## Its treasuries' budget lines, each kept under the key of the line item it funds by (see
## [method Utils.get_line_item_key]; FINANCIAL_MODEL.md, "Budgets"), each a share of the
## treasury's budget over a year: a facility's funding by facility, an agency's appropriation by
## agency, and a polity's public provision and public research. A funding line with no share funds
## none of what its facility lacks, which the facility borrows for itself; an appropriation with
## none funds all its agency lacks; and provision or research with none buys nothing.
## Resizable container — not threadsafe! Use [method set_budget_share].
var budget_shares: Dictionary[int, float] = {}
## What each of its treasuries is set to spend a year past its committed lines, by
## [code]Enums.Accounts[/code], NAN where it spends what its revenue gives it (see
## [member budgets]). Resizable container — not threadsafe! Use [method set_budget_target].
var budget_targets := PackedFloat64Array()
## Its sanctions, by the player_id of each player it sanctions: per resource, the directions of
## trade it bars, [enum SanctionFlags] bits (TRADE_MODEL.md, "Sanctions and the screened book").
## A polity's binds every player under it, and one on a polity reaches every player under that
## polity. Resizable container — not threadsafe! Use [method set_sanction].
var sanctions: Dictionary[int, PackedByteArray] = {}
## A polity's tariffs (FINANCIAL_MODEL.md, "Taxes"; TRADE_MODEL.md, "Tariffs"): per
## resource, a share of the price the cash leg pays that its players pay its government treasury on
## what a seller of another polity delivers them, the same whoever sells. Empty for a player that is
## not a polity, whose players pay their polity's. Not threadsafe! Use [method set_tariff].
var tariffs := PackedFloat64Array()
## A polity's, for a resource with a release form (resources.tsv): the most its players and their
## residents are to give the air and the ground of it, less what they take, a rate, below nothing
## where they are to take more than they give, INF for no limit; and in
## [member environmental_ceilings] the price of a unit past which it gives way, money per sim unit
## (ENVIRONMENT_MODEL.md, "What people do to it"). Empty for a player that is not a polity, whose
## players pay their polity's. Not threadsafe! Use [method set_environmental_room].
var environmental_rooms := PackedFloat64Array()
var environmental_ceilings := PackedFloat64Array() ## See [member environmental_rooms].
## A polity's: what its players and their residents have given the air and the ground since the game
## began, by resource, less what they have taken from them but for what they dug or felled. Empty for
## a player that is not a polity. Server-authoritative. Not threadsafe! Use
## [method get_environmental_release].
var environmental_releases := PackedFloat64Array()
## A polity's, by resource: how much [member environmental_releases] grew over the year past, read
## once a quarter, and in [member environmental_first_releases] over the first year read; NAN until
## that is over. With [member environmental_rooms] they are the public record of who keeps to what it
## aims at. Empty for a player that is not a polity. Server-authoritative. Not threadsafe! Use
## [method get_environmental_yearly_release] and [method get_environmental_first_release].
var environmental_yearly_releases := PackedFloat64Array()
## See [member environmental_yearly_releases].
var environmental_first_releases := PackedFloat64Array()
## A polity's, by each gas that warms a world its players stand on: what a unit of it given to the air
## now is to cost them, money per sim unit, by the end of each decade ahead, as things were going
## when the server last read them, once a quarter. Server-authoritative. Resizable container — not
## threadsafe! Use [method get_environmental_harm].
var environmental_harms: Dictionary[int, PackedFloat64Array] = {}
## A polity's border (POPULATION_MODEL.md, "Migration"): the share of an open border's flow of
## movers it lets in, from nothing to one; [member emigration_openness] is the share it lets out.
## A player that is not a polity has none, its places behind its polity's. Its AI's and its
## player's: use [method set_border].
var immigration_openness := 0.0
var emigration_openness := 1.0 ## See [member immigration_openness].
## What each of its treasuries has to spend a year past what its committed lines take, what its
## discretionary lines share, by [code]Enums.Accounts[/code], as of its administrative center's last
## interval (FINANCIAL_MODEL.md, "Budgets"); empty where it has none. Server-authoritative.
## Resizable container — not threadsafe! Use [method get_budget].
var budgets := PackedFloat64Array()
## Its treasuries' lines a year, as of its administrative center's last interval, each kept under
## the key of the line item that books its use (see [method Utils.get_line_item_key]): each
## treasury's interest, a committed line, its funding by facility and appropriation by agency, and
## a polity's public provision and its public research; INF where a line funds all its
## counterparty lacks, as an appropriation with no share does, and nothing where a funding line has
## none (see [member budget_shares]). Server-authoritative.
## Resizable container — not threadsafe! Use [method get_budget_line].
var budget_lines: Dictionary[int, float] = {}
## What each of its treasuries' revenue gives it to spend a year past its committed lines, its budget
## where it has no budget target (see [method set_budget_target]), by [code]Enums.Accounts[/code],
## as of its administrative center's last interval; empty where it has none. Server-authoritative.
## Resizable container — not threadsafe! Use [method get_revenue_budget].
var revenue_budgets := PackedFloat64Array()
## A polity's provision (FINANCIAL_MODEL.md, "A government's taxes and transfers"): per want, the
## share of its residents' whole want that its public provision buys for every decile alike, as far
## as its government treasury's line for it goes, seeded at wants.tsv's public_share; none of an
## existence want. Empty for a player that is not a polity. Not threadsafe! Use
## [method set_public_share].
var public_shares := PackedFloat64Array()
## A polity's: what its reverse tax asks a year at its line (see [method set_tax]), as of its
## administrative center's last interval, before what its government treasury passes its residents
## cuts it, every decile's payment alike, where that is less (FINANCIAL_MODEL.md, "A government's
## taxes and transfers"). Server-authoritative.
var reverse_tax_claim := 0.0
## What each of its treasuries' lenders read of it, by [enum FacilityProxy.CreditReadings], one
## block of them to a treasury by [code]Enums.Accounts[/code], as of its administrative center's
## last settlement, NAN where a treasury has no such reading, as it has no debt capacity
## (FINANCIAL_MODEL.md, "Risk", a borrower's default); empty before it.
## Server-authoritative. Resizable container — not threadsafe! Use
## [method get_treasury_credit_reading].
var treasury_credit_readings := PackedFloat64Array()

# *****************************************************************************
# persisted

var polity: PlayerProxy ## Self if [member player_class] == [code]PLAYER_CLASS_POLITY[/code].
## This player's treasury facility (its homeworld facility at game start; may be null).
var administrative_center: FacilityProxy
var has_facilities := true ## True while this player owns at least one facility ("alive" test).
## Facilities owned by this player. Resizable container — not threadsafe!
var facilities: Array[Proxy] = []
## The budget lines held off auto, by key, each at its share (see [method hold_budget_share]).
## Resizable container — not threadsafe!
var held_budget_shares: Dictionary[int, float] = {}
## The budget targets held off auto, by [code]Enums.Accounts[/code], each at its target (see
## [method hold_budget_target]). Resizable container — not threadsafe!
var held_budget_targets: Dictionary[int, float] = {}
## The taxes held off auto, by [enum Taxes], each its rate and threshold (see [method hold_tax]).
## Resizable container — not threadsafe!
var held_taxes: Dictionary[int, PackedFloat64Array] = {}
## The border held off auto, its immigration and emigration openness, or empty where it is on auto
## (see [method hold_border]). Not threadsafe!
var held_border := PackedFloat64Array()

# *****************************************************************************


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _clear_for_destruction() -> void:
	polity = null
	administrative_center = null
	facilities.clear()


# ***************************** THREAD-SAFE READ ******************************

func has_development() -> bool:
	return true


func get_player_name() -> StringName:
	return name


func get_player_class() -> int:
	return player_class


func get_polity_name() -> StringName:
	return polity.name


## Returns true if this machine's human plays this player, and so may adjust it in the GUI: in a
## single-player game, a [member human] player.
func is_local_human() -> bool:
	return human


## Returns this player's [member facilities]. proxy thread only!
func get_facilities() -> Array[Proxy]:
	return facilities


## Returns the share the budget line kept under [param key] has (see [member budget_shares]), or
## INF where it has none. proxy thread only!
func get_budget_share(key: int) -> float:
	return budget_shares.get(key, INF)


## Returns what the treasury [param account], an [code]Enums.Accounts[/code], has to spend a year
## past its committed lines (see [member budgets]), or NAN where the player has no treasuries.
## proxy thread only!
func get_budget(account: int) -> float:
	if account < 0 or account >= budgets.size():
		return NAN
	return budgets[account]


## Returns what the revenue of the treasury [param account], an [code]Enums.Accounts[/code], gives
## it to spend a year past its committed lines (see [member revenue_budgets]), or NAN where the
## player has no treasuries. proxy thread only!
func get_revenue_budget(account: int) -> float:
	if account < 0 or account >= revenue_budgets.size():
		return NAN
	return revenue_budgets[account]


## Returns what the lenders of the treasury [param account], an [code]Enums.Accounts[/code], read
## of it, [param reading], a [enum FacilityProxy.CreditReadings] (see
## [member treasury_credit_readings]), or NAN where it has none. proxy thread only!
func get_treasury_credit_reading(account: int, reading: int) -> float:
	var index := account * FacilityProxy.CreditReadings.size() + reading
	if account < 0 or reading < 0 or reading >= FacilityProxy.CreditReadings.size() \
			or index >= treasury_credit_readings.size():
		return NAN
	return treasury_credit_readings[index]


## Returns the line a year kept under [param key] (see [member budget_lines]): INF where it funds
## all its counterparty lacks, and NAN where there is none. proxy thread only!
func get_budget_line(key: int) -> float:
	return budget_lines.get(key, NAN)


## Returns what the treasury [param account], an [code]Enums.Accounts[/code], is set to spend a
## year past its committed lines (see [member budget_targets]), or NAN where it spends what its
## revenue gives it. proxy thread only!
func get_budget_target(account: int) -> float:
	if account < 0 or account >= budget_targets.size():
		return NAN
	return budget_targets[account]


## Returns the [enum SanctionFlags] this player's sanction on [param target_player_id] bars of
## [param resource_type], 0 where it bars none (see [member sanctions]). proxy thread only!
func get_sanction(target_player_id: int, resource_type: int) -> int:
	var flags: PackedByteArray = sanctions.get(target_player_id, PackedByteArray())
	if resource_type < 0 or resource_type >= flags.size():
		return 0
	return flags[resource_type]


## Returns this polity's public share of [param want] (see [member public_shares]), 0.0 where it
## sets none.
func get_public_share(want: int) -> float:
	if want < 0 or want >= public_shares.size():
		return 0.0
	return public_shares[want]


## Returns this polity's tariff on [param resource_type] (see [member tariffs]), 0.0 where it sets
## none. proxy thread only!
func get_tariff(resource_type: int) -> float:
	if resource_type < 0 or resource_type >= tariffs.size():
		return 0.0
	return tariffs[resource_type]


## Returns what this polity's players and their residents have given the air and the ground of
## [param resource_type] since the game began, less what they have taken but for what they dug or
## felled. What they put on the ground counts as what it rots to, and what they hold that is
## biogenic, such as crops and timber, as though it were in the air; 0.0 for a player that is not a
## polity. proxy thread only!
func get_environmental_release(resource_type: int) -> float:
	if resource_type < 0 or resource_type >= environmental_releases.size():
		return 0.0
	return environmental_releases[resource_type]


## Returns what this polity's players and their residents gave the air and the ground of
## [param resource_type] over the year past, less what they took (see
## [member environmental_yearly_releases]); NAN until a year is over. proxy thread only!
func get_environmental_yearly_release(resource_type: int) -> float:
	if resource_type < 0 or resource_type >= environmental_yearly_releases.size():
		return NAN
	return environmental_yearly_releases[resource_type]


## Returns the same over the first year of the record, which nothing they do later changes; NAN until
## it is over. proxy thread only!
func get_environmental_first_release(resource_type: int) -> float:
	if resource_type < 0 or resource_type >= environmental_first_releases.size():
		return NAN
	return environmental_first_releases[resource_type]


## Returns what a unit of [param resource_type] given to the air now is to cost this polity's places
## over the [param years] ahead, a time, by the warmth it adds and the work that their people lose to
## it, money per sim unit, as things are going: nothing for what warms no world they stand on.
## proxy thread only!
func get_environmental_harm(resource_type: int, years: float) -> float:
	const DECADE := 10.0 * IVUnits.YEAR
	if !environmental_harms.has(resource_type):
		return 0.0
	var harms := environmental_harms[resource_type]
	var decades := clampf(years / DECADE, 0.0, harms.size())
	var past := mini(floori(decades), harms.size() - 1)
	var harm := harms[past - 1] if past > 0 else 0.0
	return harm + (harms[past] - harm) * (decades - past)


## Returns this polity's rate a year of [param tax], an [enum Taxes] (see
## [member corporate_tax_rate]); 0.0 on an out-of-range tax. proxy thread only!
func get_tax_rate(tax: int) -> float:
	match tax:
		Taxes.TAX_WEALTH:
			return wealth_tax_rate
		Taxes.TAX_REVERSE:
			return reverse_tax_rate
	return 0.0


## Returns this polity's threshold of [param tax], an [enum Taxes], a share of its residents' mean
## wealth (see [member corporate_tax_rate]); 0.0 on an out-of-range tax. proxy thread only!
func get_tax_threshold(tax: int) -> float:
	match tax:
		Taxes.TAX_WEALTH:
			return wealth_tax_threshold
		Taxes.TAX_REVERSE:
			return reverse_tax_threshold
	return 0.0


## Returns true if [param tax], an [enum Taxes], is held off auto (see [method hold_tax]). proxy
## thread only!
func is_tax_held(tax: int) -> bool:
	return held_taxes.has(tax)


## Returns true if this polity's border is held off auto (see [method hold_border]). proxy thread
## only!
func is_border_held() -> bool:
	return !held_border.is_empty()


## Returns true if the budget line kept under [param key] is held off auto (see
## [method hold_budget_share]). proxy thread only!
func is_budget_share_held(key: int) -> bool:
	return held_budget_shares.has(key)


## Returns true if the budget target of the treasury [param account] is held off auto (see
## [method hold_budget_target]). proxy thread only!
func is_budget_target_held(account: int) -> bool:
	return held_budget_targets.has(account)


# ******************************** AI METHODS *********************************

## Registers [param facility] under this player. Marks the player "alive".
@abstract func add_facility(facility: Proxy) -> void


## Removes [param facility] from this player. Updates [member has_facilities]
## to reflect whether the player still owns any facilities.
@abstract func remove_facility(facility: Proxy) -> void


## Sanctions the player [param target_player_id], barring the [enum SanctionFlags]
## [param flags] of [param resource_type], or of every resource where it is -1; flags 0 lifts what
## it barred there (see [member sanctions]). The exchange enforces it at the match and at delivery.
## Proxy-authoritative: this change flows proxy -> server. No-op on itself as target, or on an
## out-of-range player, resource or flags.
@abstract func set_sanction(target_player_id: int, resource_type: int, flags: int) -> void


## Sets this polity's tariff on [param resource_type], or on every resource traded at a locus's
## market where it is -1, to [param rate] (see [member tariffs]). The exchange collects it at
## delivery. Proxy-authoritative: this change flows proxy -> server. No-op on a player that is not
## a polity, on an out-of-range resource, or on a negative rate or NAN.
@abstract func set_tariff(resource_type: int, rate: float) -> void


## Sets the most this polity's own are to give the strata of [param resource_type], which has a
## release form, to [param room], a rate, and the price of a unit past which it gives way to
## [param ceiling], money per sim unit (see [member environmental_rooms]). What they pay for a unit
## they give, and are paid for one they take, is the price found at which they give no more than
## that, or the ceiling where none does; so a room of 0.0 charges them the ceiling wherever they give
## more than they take, a room below nothing has this polity's treasury pay for so much more taken
## than given, and a room of INF ends the limit. What rots on the ground pays for what it rots to,
## and what being rid of a unit costs can take its price below nothing.
## Proxy-authoritative: this change flows proxy -> server. No-op on a player that is not a polity, on
## an out-of-range resource, on a room of -INF or NAN, or on a ceiling below nothing, infinite or
## NAN.
@abstract func set_environmental_room(resource_type: int, room: float, ceiling: float) -> void


## Sets this polity's public share of [param want], from 0.0 to 1.0, the share of its residents'
## whole want its provision buys (see [member public_shares]). No-op on a player that is not a
## polity, on an existence want and on a share out of range. proxy thread only!
@abstract func set_public_share(want: int, share: float) -> void


## Sets this polity's [param tax], an [enum Taxes], to [param rate] a year, past or short of
## [param threshold], a share of its residents' mean wealth (see [member corporate_tax_rate]). Its
## residents pay or are paid it at each settlement. Proxy-authoritative: this change flows
## proxy -> server. No-op on a player that is not a polity, on an out-of-range tax, on a negative,
## infinite or NAN rate, on a negative or NAN threshold, or where the tax is held (see
## [method hold_tax]).
@abstract func set_tax(tax: int, rate: float, threshold: float) -> void


## Holds [param tax], an [enum Taxes], off auto at [param rate] and [param threshold], as
## [method set_tax] takes them, until [method release_tax]. No-op where [method set_tax] would be
## but for a hold.
@abstract func hold_tax(tax: int, rate: float, threshold: float) -> void


## Returns [param tax], an [enum Taxes], to auto, where [method set_tax] sets it again. It keeps its
## rate and threshold until then.
func release_tax(tax: int) -> void:
	held_taxes.erase(tax)


## Sets this polity's border to let in [param immigration] and let out [param emigration], each the
## share of an open border's flow of movers, from 0.0, closed, to 1.0 (see
## [member immigration_openness]). Its locus's migration step moves its people by them.
## Proxy-authoritative: this change flows proxy -> server. No-op on a player that is not a polity,
## on a share outside 0.0 to 1.0 or NAN, or where the border is held (see [method hold_border]).
@abstract func set_border(immigration: float, emigration: float) -> void


## Holds this polity's border off auto at [param immigration] and [param emigration], as
## [method set_border] takes them, until [method release_border]. No-op where
## [method set_border] would be but for a hold.
@abstract func hold_border(immigration: float, emigration: float) -> void


## Returns this polity's border to auto, where [method set_border] sets it again. It keeps its
## openness until then.
func release_border() -> void:
	held_border = PackedFloat64Array()


## Sets the share of the budget line kept under [param key] (see [member budget_shares]) to
## [param value] (>= 0.0), or INF for no share (see [member budget_shares]).
## Proxy-authoritative: this change flows proxy -> server. No-op on a negative value or NAN, or
## where the line is held (see [method hold_budget_share]).
@abstract func set_budget_share(key: int, value: float) -> void


## Holds the budget line kept under [param key] off auto at the share [param value], as
## [method set_budget_share] takes it, until [method release_budget_share]. No-op on a negative
## value or NAN.
@abstract func hold_budget_share(key: int, value: float) -> void


## Returns the budget line kept under [param key] to auto, where [method set_budget_share] sets it
## again. It keeps its share until then.
func release_budget_share(key: int) -> void:
	held_budget_shares.erase(key)


## Sets what the treasury [param account], an [code]Enums.Accounts[/code], spends a year past its
## committed lines to [param value] (>= 0.0), or NAN to have it spend what its revenue gives it
## (the default). Its discretionary lines are shares of it. Proxy-authoritative: this change flows
## proxy -> server. No-op on an out-of-range account or a negative value, or where the target is
## held (see [method hold_budget_target]).
@abstract func set_budget_target(account: int, value: float) -> void


## Holds the budget target of the treasury [param account] off auto at [param value], as
## [method set_budget_target] takes it, until [method release_budget_target]. No-op on an
## out-of-range account or a negative value.
@abstract func hold_budget_target(account: int, value: float) -> void


## Returns the budget target of the treasury [param account] to auto, where
## [method set_budget_target] sets it again. It keeps its target until then.
func release_budget_target(account: int) -> void:
	held_budget_targets.erase(account)
