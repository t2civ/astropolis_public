# Schema for strata_resources.tsv

This Entity x Entity table defines resource abundance and distribution in each strata. Resources are described in `resources.descriptive.md` (only the extractable subset is relevant here). Strata are described in `strata.descriptive.md`.


## Table Data

The data type is VECTOR4. Each cell contains the following 4 float values delimited by commas:

- relative_abundance — This is %wt of the resource in the stratum. The sum of all values in a stratum should be 100 ± 1; we don't need exact summation to 100 because values are normalized internally. IMPORTANT: Include resources at very low abundance if their extraction might be economically significant. E.g., we include Helium in Earth subsurface strata because it is an important byproduct in gas drilling.
- mass_cv — Epistemic uncertainty (CV) about the mass abundance, at the stratum's `survey_level` in `strata.tsv`. Each game draws a stratum's true abundance and dispersion about the table's from these two uncertainties, each on a logarithmic scale, and the player sees the table's values. As more of the stratum is looked over they come nearer the truth, and the uncertainty falls with the square root of the looking, to about a third for each survey level (`EXPLORATION_MODEL.md`, "What is known of a place").
- dispersion — Standard deviation of the lognormal distribution of the resource in log₁₀ units, simplified to cover all spatial scales, as it lay before any was dug. This is the principle factor that allows economical extraction of low `relative_abundance` resources in heterogeneous strata (e.g., for mining and drilling). For mostly homogeneous strata like atmospheres and oceans, dispersion is 0 for most resources but may be positive for specific resources (e.g., Water in Earth's atmosphere or Wild Fisheries in Earth's ocean).
- dispersion_sd — Epistemic uncertainty (SD) about the dispersion.

The table default value is "0,0,0,0". Hence, zero-abundance cells can be left empty.

HEAT's `relative_abundance` is no share of the stratum: it is the energy its rock holds above what the surface can use, in kJ for each kg of the whole stratum, and stands apart from the sum of 100.


## Notes

1. Consider `resources.descriptive.md` notes 2 and 3 when setting `relative_abundance`. IMPORTANT: `relative_abundance` here reflects total mass, not extractable mass (the latter is accounted for by dispersion and other factors). Some real-world composition substances may be borderline between stone, regolith, industrial minerals, or other resource categories; in these cases, assign to the closest resource category by extraction context.
2. `dispersion` should be set with strong consideration of its practical effect on extraction operations such as mining (see Practical Effect of Dispersion below).
3. Cross-check: Always verify relative_abundance values against the stratum's total mass from strata.tsv. Multiply `relative_abundance / 100 * mass` to obtain the implied absolute mass in kg, then compare against known real-world estimates. Strata masses can be very large, so volatiles and biosphere resources will typically have very small relative_abundance values.
4. A deposit an Earth nation's seeded extraction works takes a mass_cv of at most 0.05 and a dispersion_sd of at most 0.015, what 2015's mines and wells knew of what they drew.
5. Prefer 1 or 2 significant digits. Use 3 for "filler" resources (usually stone and regolith) to help normalize the total abundance to ~100. Use more when mean abundance of a resource is precisely known (e.g., atmospheric components).
 
 
## Practical Effect of Dispersion

What an extraction takes of its target for the work it does is in proportion to the resource's *grade* in its stratum (`discovered` in `operations.schema.md`, 0 < grade <= 1.0): how rich the best of it is that is left to dig. In ground where none of it has been dug, as every stratum starts, that is

```
grade = min(1.0, (relative_abundance / 100.0) * (10 ^ dispersion))
```

As it is dug, the best goes first. Its dispersion shrinks in proportion to the mass left, and what has been dug counts against the ground that has been looked over, the only ground that can be dug richest first:

```
open = 1 - exp(-(10 ^ (survey_level - 3)))
grade = (abundance now) * 10 ^ (dispersion now - (dispersion at first - dispersion now) * (1 / open - 1))
```

This has several consequences:

- Dispersion provides an orders-of-magnitude boost over mean abundance. E.g., Earth near-surface concentrations of precious metal ores with mean abundance ~0.0001% and dispersion ~2.8 have a grade of ~0.06%. This makes mining economically viable.
- `survey_level` (`strata.tsv`) changes nothing while a deposit is undug, so `dispersion` is set by how rich the best of the ground is, whether anyone has looked or not. It says how long that grade lasts: where a hundredth of the ground is open, a deposit's grade falls about as fast as though there were a hundredth of it, and looking over more brings it back up, never past what it first had.
- As a deposit is drawn its grade falls faster than its mass: the larger the dispersion the faster, and the stratum's mass of the resource sets how long that takes.
- High abundance resources are capped at 1.0. E.g., Stone typically has a grade of 1.0 and keeps it. HEAT's grade is an energy in kJ/kg, which nothing caps.
- An Earth ore's `dispersion` below the surface is set so that what the world mines there is as rich as what it mines at the surface, each region as much richer or poorer than the next as its geology makes it: what depth costs is in the operations.
- Resources with dispersion = 0 (e.g., atmospheric components) have a grade equal to their mass fraction, however much of them is looked over.
