# Schema for strata.tsv

Strata are volumes of natural or artificial bodies that have defined resource composition, or are templates for resource composition in the case of generic strata. Most strata have the simplified geometry of a sphere or sphere shell, or a fraction thereof (where spherical fraction is defined but not area boundaries). Strata are described in `strata.descriptive.md`.


## Fields

- name (1st column) — See Name Construction below.
- generic_body_class — Empty unless generic strata.
- locus — Non-generic strata only. The locus the stratum belongs to, by its body's name exactly as I, Voyager's body tables give it: the table's prefix and the body's row name. Examples: PLANET_EARTH, MOON_PHOBOS, PLANET_CERES (Ceres is in planets.tsv), ASTEROID_4_VESTA (asteroids carry their number). A name no body has leaves the stratum unused.
- body_radius — Mean radius of the body (to sea level or other standard reference).
- polity — Usually empty. For Earth "continental" strata, it is its regional subdivision, as in the names of the Earth nations' strata (except Antarctica which is empty). Who owns the stratum, apart from where it lies.
- region — The region of its locus the stratum lies in, or blank where it spans the locus, as the atmosphere and the ocean do. A facility stands on the strata of its own region and those that span the locus (see `region` in facilities.tsv). For Earth "continental" strata it is that subdivision, Antarctica included.
- stratum_group — Item name without body or territory prefix. Abbreviate CONTINENTAL as CONT. In the case of Small/Undifferentiated Bodies and Generic, it is simply BULK.
- depth — Mean radius minus inner boundary radius of the specific stratum. For bulk strata, mean radius of the body. 0 for generic strata.
- thickness — Thickness of the stratum. For bulk strata, this should be the same as depth. 0 for generic strata.
- spherical_fraction — Fraction of spherical area for strata that include regional boundaries (e.g., Earth territories, Moon terrae versus maria, Mars polar cap, etc.). Use 1 when not applicable, including generic strata.
- area — Surface area of the stratum at its outer radius boundary, treating all bodies as spherical. 0 for generic strata.
- volume — Volume of the stratum. 0 for generic strata.
- density — Mean density of the stratum. Mean expectation density for generic strata.
- mass — Total mass of the stratum. 0 for generic strata.
- survey_level — A value from 0 to 10 (decimals allowed) for how much the stratum has been looked at as a game starts: what composition it is known to have and where its deposits lie. It is a logarithmic scale of how often all its ground has been looked over as closely as a mine needs: once at 3, ten times as often for each level more, a tenth as often for each level less. Looking at it, digging it and the advance of planetary science raise it in play. It sets how much of its ground can be dug richest first (`strata_resources.schema.md`, Practical Effect of Dispersion). Construct the scale considering all strata in the table. 0 for generic strata. For calibration:
   - 0. Next to nothing is known.
   - 0.5 Theoretical models with moderate uncertainty.
   - 2.5. Lunar regolith (excluding polar).
   - 3. All of its ground looked over once.
   - 5. Earth near-surface areas that have been extensively explored for resource extraction.
   - 7. Earth surface that is fully surveyed and explored.
   - 10. Earth atmosphere — near perfect knowledge of a mostly homogeneous composition (no uncertainty about deposits).
- temperature, temperature_spread — The mean of a year's warmth over the stratum's ground, and how far it spreads from place to place, one standard deviation. Blank, with the next four, where nothing grows or none is known yet. An atmosphere's `temperature` is the mean over all the ground and sea of its world, from which the world warms and cools as its air, its light and what heat is set free there change; blank where its world's warmth is to stay as it is.
- settlement_offset, daily_spread — How much warmer than the ground's mean it is where the stratum's people live, weighed by their number, and how far their days lie from their year's mean, one standard deviation over days and people alike. The two give how far those days fall short of a type's `heating_base_temperature` (`populations.tsv`). Blank where no one lives.
- working_offset — What the land's seasons, damp and sun add to how warm it is where its people live, for how much of their work the heat takes (`work_half_temperatures` in `populations.tsv`): Russia's summers stand far over its year, and India's year is hot throughout. Blank where no one lives.
- rain, rain_spread — The mean of a year's rain over the ground, and how far that spreads from place to place, one standard deviation as a share of the mean.
- sunlight — The sunlight that reaches the ground, the year round.
- primary_production — What grows a year on an area of it, as carbon, where a place is told that and not its climate, as a sea is what its plankton grows. Blank elsewhere.
- biodiversity — How many species live wild on it as a new game starts, as an effective number: as many as it would have if each were as common as the next. Its ground keeps that many for as long as it is as wild as it starts, and fewer or more as that changes (`kept_species` in `globals.tsv`; `ENVIRONMENT_MODEL.md`, "Biomes"). At 0, the default, one on which anything grows starts with what its ground could keep as a single place, all its own.
- endemism — The share of those found nowhere else. The rest it shares with the strata of its locus that life can pass to it from, those of its own zone. Default 1.
- heat_uptake — For an atmosphere, how much more its world takes in than it radiates as a new game starts, an area of it. On Earth it is what the deep sea still took up. Default 0, a world at rest.
- survey_note — A very brief qualitative note that justifies the value provided in survey_level. "NA" for generic strata.


## Name Construction

The `name` field is constructed as follows:
- For non-generic strata, join locus, territory if applicable (including ANTARCTICA), and strata_group. Examples: PLANET_EARTH_ATMOSPHERE, PLANET_EARTH_ANTARCTICA_CONT_ICE_BODIES, PLANET_EARTH_USA_CONT_SHELF.
- For generic strata, convert the strata name to CONSTANT_CASE. Example: CLASS_M_BULK.


## Notes

1. Internal consistency is required within a stratum given the simplified geometry (see Tests).
2. Adjacent strata won't always "fit" perfectly at boundaries. These will be misaligned where a boundary is an area-weighted mean adjacent to strata of different thicknesses, e.g., the Moon's mantle upper boundary adjacent to Maria and Terrae crust. However, adjacent boundaries should be reasonably close on the scale of body_radius.
3. Atmospheres will have tiny mean densities given the volume construction; this is OK.
4. Don't worry too much about getting survey_level exactly right; these will be cross-calibrated after we have all strata.
5. Resource compositions of strata are defined in strata_resources.tsv.
6. Which modules can work a stratum, and its geology's factors on them, are defined in strata_modules.tsv. The zone a stratum lies in is its stratum group's (`zone` in stratum_groups.tsv).


## Tests

Verify within rounding error:

1. Lengths consistency within a stratum:
  - For bulk strata: body_radius = depth = thickness
  - For innermost strata (usually "Core"): body_radius = depth > thickness
2. Area:
  - Bulk or innermost strata (as sphere): area = spherical_fraction × 4π × thickness^2
  - Calculate: inner_radius = body_radius - depth; outer_radius = inner_radius + thickness. area = spherical_fraction × 4π × outer_radius^2
3. Volume:
  - Bulk or innermost strata (as sphere): volume = spherical_fraction × 4π/3 × thickness^3
  - Thin shell approximation (if thickness <= 1% of inner_radius): volume = area × thickness
  - Sphere shell (if thickness > 1% of inner_radius): volume = spherical_fraction × 4π/3 × (outer_radius^3 - inner_radius^3)
3. mass = volume × density.
