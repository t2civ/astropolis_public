# Schema for processes.tsv

A process changes what a stratum holds of itself, no one running it: what is dead rots (`ENVIRONMENT_MODEL.md` in the development repository, "Processes"). It goes wherever its zone's ground holds what it turns, on every world with an air and a climate, at a pace that rises with the warmth.

Order matters: a process listed after another of its zone finds, in the same interval, what that one left.

## Fields

- name (1st column) — Process name per data table instructions.
- zone — The zone whose strata it goes on in (`zones.tsv`).
- resource — What it turns (`resources.tsv`), which the stratum holds.
- rate — The share of that it turns a year at 10 °C.
- warmth_ratio — How many times faster it goes for each 10 °C warmer (> 0; 1: at one pace however warm).
- in_atmos, in_atmos_ratios — What it takes from the air, in tonnes for each tonne turned.
- out_atmos, out_atmos_ratios — What it gives the air, likewise.
- out_ground, out_ground_ratios — What it leaves in the stratum, likewise.

## Notes

1. What goes in equals what comes out, by mass, carbon and nitrogen, which `tests/recipe_check.py` in the development repository checks.
2. The rates are fitted to the dead matter and the soils that Earth's lands hold, given what grows on them (`earth/environment-soils.md` in the development repository's `docs/`).
