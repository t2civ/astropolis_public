# Schema for functional_groups.tsv

A functional group is a kind of life that grows of itself on a biome's wild ground: ecology's functional groups, as trees, grasses and fish (`ENVIRONMENT_MODEL.md`, "Biomes"). What each could grow follows from its place, by one law; these are the numbers of the law that are the group's own, and the rest are in `globals.tsv`. What farms and plantations grow is their operations', and no row here.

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
- harvest — TABLE_ROW `resources.tsv`. What it is harvested as, which an extraction lists in its `target_deposits` (`operations.tsv`) and its owner sells where it stands. Blank for what nobody harvests; one group at most for each resource.
- harvest_share — With `harvest`: the share of the carbon felled or caught with it that is in the harvest (0 < value ≤ 1): the trunk of a tree. The rest is taken from what stands with it.
- harvest_stand — With `harvest`: how much stands on an area of wild ground, as carbon, where a unit of the recipes that harvest it takes what their `target_rate` says. Where nearly none stands it takes twice the share of this that does, and among plenty never twice as much.
- dead_form — TABLE_ROW `resources.tsv`. What its dead become on the ground they fall on, by the carbon in them. Blank for a group whose growth and death are part of what its place's air and water already trade, as fish are.
- in_atmos, in_atmos_ratios — With `dead_form`: what it takes from the air as it grows, in tonnes for each tonne of its `dead_form` that what it grows would come to.
- out_atmos, out_atmos_ratios — With `dead_form`: what it gives the air as it grows, likewise.
- stand_cv — How far a new game's stands lie from their seeds in `strata_functional_groups.tsv`, one standard deviation as a share of the seed: how well what stood is known.
