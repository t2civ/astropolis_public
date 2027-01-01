# Schema for events.tsv

Each row is a kind of chance event: what strikes now and then that nobody chose, rare and large
where it lands (`RANDOMNESS_MODEL.md`). The code never names a kind, so a kind that
strikes what others strike is a new row.


## Table Data

- strikes — `Enums.EventTargets`: what it strikes, and so what is counted to say how often.
  - `PLANT` — Each separate plant of a facility's modules, its units over its `plant_size`
    (`modules.tsv`) and never fewer than one. The rows that strike plant take their part of what
    wears out, so a module's `service_life` is what its plant lasts with them in it.
- rate — FLOAT32, 1/yr: how many times a year it strikes one of these, with all in order.
- owed_rise — FLOAT32, 1/yr: how much of its rate each year of upkeep that the plant is owed adds.
- severity — FLOAT32: the share that the typical strike takes of what it strikes, the median's.
- severity_spread — FLOAT32: how widely strikes differ, a standard deviation in tenfolds. What a
  strike would take past the whole is cut off there.


## Notes

1. `ACCIDENT` takes a tenth of a percent of plant a year, a little under what insurers charge
   industry for fire and breakdown, a few tenths of a percent of the plant's value. One in six
   takes the whole of what it strikes, as a cause that equipment and its spare share does. How much
   oftener neglected plant has them is a guess.
