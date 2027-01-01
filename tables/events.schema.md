# Schema for events.tsv

Each row is a kind of chance event: what strikes now and then that nobody chose, rare and large
where it lands (`RANDOMNESS_MODEL.md`). The code never names a kind, so a kind that
strikes what others strike is a new row.


## Table Data

- strikes — `Enums.EventTargets`: what it strikes, and so what is counted to say how often.
  - `PLANT` — Each separate plant of a facility's modules, its units over its `plant_size`
    (`modules.tsv`) and never fewer than one. The rows that strike plant take their part of what
    wears out, so a module's `service_life` is what its plant lasts with them in it. They name a
    `severity`.
  - `TECHNOLOGY` — Each technology, and one of the players at work in it, in proportion to its part
    of what moves its state of the art. Its years are of progress: the time the world's ordinary work there would have
    taken at the start's pace to move the state of the art as far. Research's ordinary luck is as
    much poorer as these rows make it richer, so they quicken no technology on average. They name a
    `gain` and a `return_time`.
- rate — FLOAT32, 1/yr: how many times a year it strikes one of these, with all in order.
- owed_rise — FLOAT32, 1/yr: how much of its rate each year of upkeep that the plant is owed adds.
- severity — FLOAT32: the share that the typical strike takes of what it strikes, the median's;
  blank for a kind that takes nothing. What a strike would take past the whole is cut off there.
- gain — FLOAT32: what the typical strike multiplies what it strikes by, the median's; for a
  technology, the pace of its finder's ideas. Blank for a kind that gives nothing.
- spread — FLOAT32: how widely strikes differ in what they take or give, a standard deviation in
  tenfolds.
- return_time — FLOAT32, yr: how long the log of what a strike gives takes to fall by a factor of
  e, in years like the rate's; blank where nothing comes back.


## Notes

1. `ACCIDENT` takes a tenth of a percent of plant a year, a little under what insurers charge
   industry for fire and breakdown, a few tenths of a percent of the plant's value. One in six
   takes the whole of what it strikes, as a cause that equipment and its spare share does. How much
   oftener neglected plant has them is a guess.
2. `BREAKTHROUGH` is a guess: with some six hundred technologies, about six a year at the start, as
   many as the great prizes of science mark, each some eight years' work done in three.
