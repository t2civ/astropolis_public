# resource_units.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name ResourceUnits
extends Object

## The units the GUI shows a resource in, by its kind of quantity ([enum Enums.QuantityKinds]).
##
## Mass, energy and compute each take a ladder of units a thousandfold apart, its steps counted
## from the kilogram, the watt-hour and the flop: mass in tonnes at a tonne and above (t, kt,
## Mt, ...) and in grams below it (kg, g, mg, ...), energy in watt-hours and compute in flops, each
## SI-prefixed. Mass or energy moved over a distance or held over a time takes its ladder with km
## or y after it, and leave to give a mass or to set energy free as heat takes its own. A display picks the step at which a price reads from 1.00 to 999 dollars
## ([method get_step]). Hours take the one unit. Main thread (it reads [IVQFormat]'s prefixes).

const _MASS := Enums.QuantityKinds.QUANTITY_KIND_MASS
const _ENERGY := Enums.QuantityKinds.QUANTITY_KIND_ENERGY
const _TIME := Enums.QuantityKinds.QUANTITY_KIND_TIME
const _COMPUTE := Enums.QuantityKinds.QUANTITY_KIND_COMPUTE
const _MASS_DISTANCE := Enums.QuantityKinds.QUANTITY_KIND_MASS_DISTANCE
const _MASS_TIME := Enums.QuantityKinds.QUANTITY_KIND_MASS_TIME
const _ENERGY_DISTANCE := Enums.QuantityKinds.QUANTITY_KIND_ENERGY_DISTANCE
const _ENERGY_TIME := Enums.QuantityKinds.QUANTITY_KIND_ENERGY_TIME
const _ALLOWANCE := Enums.QuantityKinds.QUANTITY_KIND_ALLOWANCE
const _ENERGY_ALLOWANCE := Enums.QuantityKinds.QUANTITY_KIND_ENERGY_ALLOWANCE
## The furthest step from the ladder's base a display picks, past which a price reads outside 1.00
## to 999: the SI prefixes run out a step or two further.
const MAX_STEP := 9

const _WATT_HOUR := IVUnits.WATT * IVUnits.HOUR


## Returns the step of [param kind]'s ladder at which [param price], money a sim unit, reads from
## 1.00 to 999 dollars rounded to three figures; a price of nothing or none takes the step a
## kind's prices most often read at (the tonne, the megawatt-hour, the zettaflop). A kind with one
## unit has the one step, 0.
static func get_step(kind: int, price: float) -> int:
	if kind == _TIME:
		return 0
	var dollars := price * _get_base(kind) / IVUnits.USD # a step-0 unit's
	if !(dollars > 0.0 and is_finite(dollars)):
		return _get_default_step(kind)
	var step := -floori(log(dollars) / log(1000.0))
	var shown := dollars * 1000.0 ** step
	if shown < 1.0: # the log can be one off at a power of 1000
		step += 1
	elif shown >= 1000.0:
		step -= 1
	if dollars * 1000.0 ** step >= 999.5: # rounds to 1000 at three figures: 1.00 a step down
		step -= 1
	return clampi(step, -MAX_STEP, MAX_STEP)


## Returns how many sim units [param kind]'s unit at [param step] holds.
static func get_multiplier(kind: int, step: int) -> float:
	return _get_base(kind) * 1000.0 ** step


## Returns the symbol of [param kind]'s unit at [param step] ("kt", "MWh km", "h").
static func get_symbol(kind: int, step: int) -> String:
	var symbol: String
	match kind:
		_TIME:
			return "h"
		_COMPUTE:
			return _get_prefix(step) + "flop"
		_MASS, _MASS_DISTANCE, _MASS_TIME, _ALLOWANCE:
			symbol = _get_prefix(step - 1) + "t" if step >= 1 else _get_prefix(step + 1) + "g"
		_:
			symbol = _get_prefix(step) + "Wh"
	if kind == _MASS_DISTANCE or kind == _ENERGY_DISTANCE:
		return symbol + " km"
	if kind == _MASS_TIME or kind == _ENERGY_TIME:
		return symbol + " y"
	return symbol


# Sim units in step 0 of the kind's ladder, or in its one unit.
static func _get_base(kind: int) -> float:
	match kind:
		_MASS, _ALLOWANCE:
			return IVUnits.KG
		_MASS_DISTANCE:
			return IVUnits.KG * IVUnits.KM
		_MASS_TIME:
			return IVUnits.KG * IVUnits.YEAR
		_ENERGY, _ENERGY_ALLOWANCE:
			return _WATT_HOUR
		_ENERGY_DISTANCE:
			return _WATT_HOUR * IVUnits.KM
		_ENERGY_TIME:
			return _WATT_HOUR * IVUnits.YEAR
		_COMPUTE:
			return IVUnits.FLOP
	return IVUnits.HOUR # _TIME


static func _get_default_step(kind: int) -> int:
	match kind:
		_MASS, _MASS_DISTANCE, _MASS_TIME, _ALLOWANCE:
			return 1 # t
		_ENERGY, _ENERGY_DISTANCE, _ENERGY_TIME, _ENERGY_ALLOWANCE:
			return 2 # MWh
	return 7 # Zflop


# The SI prefix of 1000^[param exponent], clamped to the prefixes there are.
static func _get_prefix(exponent: int) -> String:
	var symbols := IVQFormat.prefix_symbols
	var none := symbols.find("")
	return symbols[clampi(none + exponent, 0, symbols.size() - 1)]
