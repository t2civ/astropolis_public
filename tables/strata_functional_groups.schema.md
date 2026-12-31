# Schema for strata_functional_groups.tsv

This Entity x Entity table gives what stands of each functional group (`functional_groups.tsv`) on each stratum at game start. They are game-start values: read once in a new game, each drawn about its seed by the group's `stand_cv`, and kept as the biome's state from then on.

## Table Data

The data type is FLOAT, with its unit inline: the mass of the carbon in all that stands, trunks, branches and roots (e.g., `1.77e10 t`), or in all the fish that swim there.

An empty cell means none stands. It grows only from what stands, so a group with nothing standing stays gone.

## Notes

1. A stratum must have a climate, or a production, in `strata.tsv` for anything to live on it.
2. What it could grow to is never given: that follows from the climate.
3. Trees are the timber standing in 2015 (`earth/environment-living-stocks.md`, "The forests' timber") at 0.25 carbon, over the share of a tree's carbon in its trunk (`harvest_share`).
