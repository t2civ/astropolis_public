# locus_proxy.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
@abstract
class_name LocusProxy
extends Proxy

## [LocusProxy] is a place facilities stand, hosting them and aggregating their
## stats. Each corresponds to an [IVBody] in the simulation; a small-bodies group
## will be one too (PRODUCTION_MODEL.md, "Strata and processes").
##
## The server-side locus aggregates component data from its facilities and exposes
## stratum composition (atmosphere, surface, subsurface). It gains a
## [MarketProxy] when it has a facility.
##
## Indexed getters here (notably the per-stratum [code]get_stratum_*[/code]
## reads) are defensive: an out-of-range index returns a safe default. See
## AI_ARCHITECTURE.md, "Trust the server; guard against AI".
##
## To get the corresponding scene-tree [code]IVBody[/code] node use
## [code]IVBody.bodies[body_name][/code]. Be aware that the SceneTree runs
## on the main thread!
##
## To modify AI, see [BaseAI] and the [code]*_base_ai.gd[/code] files.
##
## WARNING: Lives on the proxy thread. Containers and many methods are not
## threadsafe; accessing non-container properties is safe.


## Emitted when a position at this locus changes. [param position_key] is the
## 3-element key [resource_type, ordinal_quarter, trader_id]. [param value] is the
## resulting position [signed_quantity, price] (empty if the position cleared); the
## quantity sign gives the side (+ long, − short). [param ask] and [param bid] are the
## trader's outstanding ask and bid [quantity, price] for this instrument; an empty
## array is a cleared ask or bid.
signal positions_changed(position_key: PackedInt32Array, value: PackedFloat64Array,
		ask: PackedFloat64Array, bid: PackedFloat64Array)


var locus_id := -1  ## Index into [member ProxyBus.locus_proxies].
var body_name: StringName  ## Name of its [IVBody], which the tables name the locus by.
var body_flags := 0  ## Flags of its [IVBody], from [enum IVBody.BodyFlags].
var shade_factor: float  ## Average fraction of time this locus's sites are shaded from the sun (day-night or orbital eclipse).
var solar_transmission: float  ## Atmospheric transmission of sunlight, in [0, 1] (1.0 = airless/transparent).
var wind_factor: float  ## Wind-power capacity factor for this locus; NAN if wind power is unavailable here.
var solar_irradiance := 1.0  ## Solar irradiance at this locus, normalized to 1.0 at 1 AU; refreshed ~weekly.

# *****************************************************************************
# persisted

var has_satellites := false  ## True while this locus has at least one satellite.
var has_facilities := false  ## True while this locus hosts at least one facility.
## Parent locus, or null for the top locus only.
var parent: LocusProxy
## The loci of the bodies directly below its own that have one, keyed by name. Resizable
## container — not threadsafe!
var satellites: Dictionary[StringName, LocusProxy]
## Facilities at this locus. Resizable container — not threadsafe!
var facilities: Array[Proxy] = []
## The market at this locus, or null if it has no facility yet.
var market: MarketProxy

# *****************************************************************************

## Positions at this locus, keyed by the 3-element position key
## [resource_type, ordinal_quarter, trader_id] (the delivery locus is this locus).
## Values are [signed_quantity, price]; the quantity sign gives the side (+ long,
## − short). Server-maintained; read-only here.
var positions: Dictionary[PackedInt32Array, PackedFloat64Array] = {}


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _clear_for_destruction() -> void:
	parent = null
	satellites.clear()
	facilities.clear()
	market = null


# ***************************** THREAD-SAFE READ ******************************

func has_development() -> bool:
	return has_facilities


func get_locus_name() -> StringName:
	return name


func get_body_name() -> StringName:
	return body_name


func get_body_flags() -> int:
	return body_flags


## Returns this locus's [member facilities]. proxy thread only!
func get_facilities() -> Array[Proxy]:
	return facilities


func get_market() -> MarketProxy:
	return market


## Returns the environmental capacity factor for renewable-power operation
## [param operation_type] at this locus, in [0, 1]; NAN if it is not a renewable
## this locus models (e.g. hydro/tidal) or that renewable is unavailable here.
@abstract func calculate_capacity_factor(operation_type: int) -> float


# The survey: what its market's facilities hold, use and could make, and what supplying it costs, as
# a statistics office publishes it, monthly and in aggregate (PRODUCTION_MODEL.md, "The survey"). Any actor reads it.

## Returns the game time its last survey was taken, -INF before its first. A survey is taken once a
## month, on a day of the locus's own, and holds until the next.
@abstract func get_survey_time() -> float


## Returns the stock of [param resource_type] its facilities held when its last survey was taken.
## NAN where the survey withheld it, as it withholds every figure of a resource fewer than three of
## its facilities hold, use or could make, and before its first survey.
@abstract func get_survey_stock(resource_type: int) -> float


## Returns its facilities' use of [param resource_type] when its last survey was taken, each
## facility's averaged over its time horizon, a second; withheld as [method get_survey_stock] is.
@abstract func get_survey_use(resource_type: int) -> float


## Returns the most of [param resource_type] its facilities' plant in service could make a second at
## full run when its last survey was taken, their inputs supplied; withheld as
## [method get_survey_stock] is. Short of [method get_survey_use], its market can't meet its use
## without plant laid up or trade.
@abstract func get_survey_production_capacity(resource_type: int) -> float


## Returns its market's cost of supply of [param resource_type] when its last survey was taken: the
## long-run marginal cost of its facilities that make it, each weighed by its production capacity,
## in [method MarketProxy.get_price] units, where its price comes back to as its makers build to its
## use (see [method FacilityProxy.get_inventory_long_run_marginal_cost]). NAN where fewer than three
## of its facilities make it and would build for it, which the survey withholds, and before its
## first survey.
@abstract func get_survey_supply_cost(resource_type: int) -> float


# Strata. The composition layers live on the server.

## Returns true if this locus has any stratum composition layers.
@abstract func has_strata() -> bool


## Returns the number of stratum composition layers on this locus.
@abstract func get_n_strata() -> int


## Returns the name of the stratum at [param index].
@abstract func get_stratum_name(index: int) -> StringName


## Returns the polity name of the stratum at [param index] ([code]&""[/code]
## for commons strata).
@abstract func get_stratum_polity(index: int) -> StringName


## Returns the density of the stratum at [param index].
@abstract func get_stratum_density(index: int) -> float


## Returns the stratum-group index of the stratum at [param index].
@abstract func get_stratum_stratum_type(index: int) -> int


## Returns the thickness of the stratum at [param index].
@abstract func get_stratum_thickness(index: int) -> float


## Returns the volume of the stratum at [param index].
@abstract func get_stratum_volume(index: int) -> float


## Returns the total mass of the stratum at [param index].
@abstract func get_stratum_total_mass(index: int) -> float


## Returns the body radius cached on the stratum at [param index].
@abstract func get_stratum_body_radius(index: int) -> float


## Returns the per-resource mass array for the stratum at [param index], of a resource that is no
## matter, such as the heat of rock, its energy.
@abstract func get_stratum_masses(index: int) -> PackedFloat64Array


## Returns the per-resource dispersion array for the stratum at [param index].
@abstract func get_stratum_dispersions(index: int) -> PackedFloat64Array


## Returns [code][abundance, abundance_sd, dispersion, dispersion_sd, base_deposit,
## discovered][/code] of [param resource_type] in the stratum at [param index], as estimated: its
## share of the stratum's mass, how unevenly it lies (log10 units), how far off each may be, and the
## best grade there is and the best in the ground that has been looked over. A share or a grade of
## what is no matter, such as the heat of rock, is an energy for the stratum's mass.
@abstract func get_stratum_resource_data(index: int, resource_type: int) -> PackedFloat64Array


## Returns the estimated mass of [param resource_type] in the stratum at
## [param index] (extraction-subset resources only), or its energy where it is no matter.
@abstract func get_stratum_mass(index: int, resource_type: int) -> float


## Returns the estimated mass fraction of [param resource_type] in the stratum
## at [param index].
@abstract func get_stratum_mass_fraction(index: int, resource_type: int) -> float


## Returns the spatial dispersion (log10 units) of [param resource_type] in the
## stratum at [param index].
@abstract func get_stratum_dispersion(index: int, resource_type: int) -> float


## Returns the coefficient of variation of the estimated mass of
## [param resource_type] in the stratum at [param index].
@abstract func get_stratum_mass_cv(index: int, resource_type: int) -> float


## Returns the coefficient of variation of the dispersion of
## [param resource_type] in the stratum at [param index].
@abstract func get_stratum_dispersion_cv(index: int, resource_type: int) -> float


## Returns the best grade [param resource_type] is taken to have in the stratum at [param index],
## were all its ground looked over.
@abstract func get_stratum_base_deposit(index: int, resource_type: int) -> float


## Returns the grade at which [param resource_type] is taken to be dug next in the stratum at
## [param index]: the best left in the ground that has been looked over.
@abstract func get_stratum_discovered(index: int, resource_type: int) -> float


## Returns the greatest grade among [param resource_types] in the stratum at [param index]
## ([method get_stratum_discovered]).
@abstract func get_stratum_max_discovered(index: int, resource_types: PackedInt32Array) -> float


## Returns the per-resource coefficient-of-variation array for masses in the
## stratum at [param index].
@abstract func get_stratum_masses_cv(index: int) -> PackedFloat64Array


## Returns the per-resource coefficient-of-variation array for dispersions in
## the stratum at [param index].
@abstract func get_stratum_dispersions_cv(index: int) -> PackedFloat64Array


## Returns the per-resource array of grades for the stratum at [param index]
## ([method get_stratum_discovered]).
@abstract func get_stratum_discoveries(index: int) -> PackedFloat64Array


## Returns how well the stratum at [param index] is known: each level is ten times the looking of the
## one below, and at 3.0 all its ground has been looked over once, as closely as a mine needs.
@abstract func get_stratum_survey_level(index: int) -> float


## Returns the inner radius of the stratum at [param index] (0.0 for an
## undifferentiated body).
@abstract func get_stratum_inner_radius(index: int) -> float


## Returns the spherical fraction (of a theoretical whole-sphere stratum) of the
## stratum at [param index].
@abstract func get_stratum_spherical_fraction(index: int) -> float


## Returns true if the stratum at [param index] is the locus's atmosphere.
@abstract func get_stratum_atmosphere(index: int) -> bool


# ******************************** AI METHODS *********************************

## Registers [param satellite] under this locus. Updates [member has_satellites].
@abstract func add_satellite(satellite: LocusProxy) -> void


## Removes [param satellite] from this locus. Updates [member has_satellites].
@abstract func remove_satellite(satellite: LocusProxy) -> void


## Registers [param facility] at this locus. Updates [member has_facilities].
@abstract func add_facility(facility: Proxy) -> void


## Removes [param facility] from this locus. Updates [member has_facilities].
@abstract func remove_facility(facility: Proxy) -> void
