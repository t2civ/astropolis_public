# Schema for functional_groups.tsv

A functional group is a kind of life that grows of itself on a biome's wild ground: ecology's functional groups, as trees, grasses and fish (`ENVIRONMENT_MODEL.md`, "Biomes"). What each could grow follows from its place, by one law; these are the numbers of the law that are the group's own, and the rest are in `globals.tsv`. What farms, herds and plantations grow is their operations', and no row here.

Order matters: a group listed before another of its zone stands taller, and has the light first.

## Fields

- name (1st column) — Functional group name per data table instructions.
- zone — The zone it lives in (`zones.tsv`): land's on its surface, fish in the ocean.
- lifetime — How long what stands of it lives, on average (> 0). A share of what stands dies each year, one over this.
- standing_share — The share of what its place offers that goes into what stands of it (0 < value ≤ 1). For a plant the rest is a year's leaves and roots; for fish it is what the plankton and all that eats it on the way to them breathe out and shed.
- half_stand — What has to stand to take up half of what the place offers, as a share of the most that could stand there (0 < value < 1). The smaller it is, the sooner the group comes back from few. Left alone, one less this share of that most stands.
- least_damp — The least damp it lives in: what the rain would let grow there over what the warmth would. Blank for a group of the water, whose place is told what it grows (`primary_production` in `strata.tsv`), as the next two are.
- min_temperature — The coldest it lives in, a year's mean.
- max_temperature — The hottest it lives in, a year's mean.
