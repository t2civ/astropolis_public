# itab_orbit.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name ITabOrbit
extends MarginContainer

## "Orbit" tab subpanel for [InfoPanel]. Shows orbital elements of the
## selected body. Currently a stub.

const SCENE := "res://public/ui/itab_orbit.tscn"


const PERSIST_MODE := IVGlobal.PERSIST_PROCEDURAL
const PERSIST_PROPERTIES: Array[StringName] = []


## Refreshes the orbit tab. Wired to [InfoTabContainer]'s shared 1 s timer.
## Currently a stub.
func timer_update() -> void:
	pass
