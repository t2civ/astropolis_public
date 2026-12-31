# Schema for processes.tsv

A process changes what a stratum holds of itself, no one running it: what is dead rots, and what people give the air burns up in it or is washed out (`ENVIRONMENT_MODEL.md`, "Processes"). It goes wherever its zone's strata hold what it turns, on every world with an air and a climate, the ground's at a pace that rises with the warmth.

Order matters: a process listed after another of its zone finds, in the same interval, what that one left.

## Fields

- name (1st column) — Process name per data table instructions.
- zone — The zone whose strata it goes on in (`zones.tsv`).
- resource — What it turns (`resources.tsv`), which the stratum holds.
- rate — The share of that it turns a year at 10 °C.
- warmth_ratio — How many times faster it goes for each 10 °C warmer (> 0; 1: at one pace however warm). 1 for a process of the air.
- rain — FLOAT32, in `mm/y`. The rain under which it goes at its rate, its pace in proportion to what falls on the air's world, sea and land together: none falls, and nothing goes. 0 (default) where it doesn't wait on rain.
- in_atmos, in_atmos_ratios — What it takes from the air, in tonnes for each tonne turned.
- out_atmos, out_atmos_ratios — What it gives the air, likewise.
- out_ground, out_ground_ratios — What it leaves on the ground, likewise: in the stratum, or where a process of the air brings it down with the rain, on each land and sea by the rain that falls there.

## Notes

1. What goes in equals what comes out, by mass, carbon and nitrogen. Add them up after editing a row.
2. The ground's rates are fitted to the dead matter and the soils that Earth's lands hold, given what grows on them.
3. A process of the air slows as the air runs out of what it takes, and stops without it: methane never burns on Titan.
4. Methane's rate is one life of 10.7 years, which 1750's air and 2015's both come to with one wild. Carbon monoxide and ethane last some two months, and sulfur dioxide and the haze it makes four and a half days under Earth's rain. What burns up leaves carbon dioxide, so a government that charges for that charges for them by what they become.
