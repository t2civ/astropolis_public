# Schema for facilities_resources.tsv

This Entity x Entity table defines resource quantities at facilities at simulation start in 2015. Facilities are described in `facilities.descriptive.md`. Resources are described in `resources.descriptive.md`.


## Table Data

The data type is VECTOR2; each cell contains the following 2 float values delimited by a comma:
- reserve — Inventory reserved for future use by the facility. What it uses as the game starts is read from it, as the use that a time horizon of the facility's would draw down, a month at a nation; so what is only kept, as most spent fuel, goes in `surplus`.
- surplus — Excess inventory available for sale. Usually 0 if facility is net consumer and >0 if net producer.

Table default is "0,0"; leave cell empty if `reserve` and `surplus` are zero.


## Notes

1. All values are resource quantities in tonnes (`@DATA_UNIT=t`), or in the unit an element gives after its number (`3.01e6 kg`).
2. The two values sum to total present inventory: `stock` = `reserve` + `surplus`.
