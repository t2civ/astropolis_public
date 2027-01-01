# Schema for globals.tsv

Game-wide scalar values that are not properties of any entity. The table is
`@DB_ANONYMOUS` and holds exactly one row, so there is no entity name; code reads it as
row 0.

Values here are game-start seeds at the 2015 vintage, like every other seed in
`public/tables/`, except `haul` and the numbers of the laws of growth, of species, of water, of the seas' gases and of what digging shows, which hold through the game.


## Table Data

- information_pool — FLOAT in `bit`. The pool of Shannon information the whole game draws on, from
  which each facility's `information_fraction` in `facilities.tsv` samples. See the Information
  section of `facilities.schema.md` for how sampling and shared content work.
- haul — FLOAT32, a share. The length of every locus's haul as a share of its body's mean
  radius, one share for every locus: what a unit moved from a stock to its user draws of
  its carrier's service (`storage_classes.tsv`, carrier). 0 moves everything for nothing.
- light_use_efficiency, rain_use_efficiency — FLOAT32, in `g/MJ` and `g/(m^2 mm)`, of carbon.
  The most that plants grow by the sunlight that reaches the ground and by the rain that falls on
  it, were a leaf never short of carbon dioxide. A place grows by the lesser of the two
  (`ENVIRONMENT_MODEL.md`, "Biomes").
- growth_half_temperature, growth_temperature_width — FLOAT32, in `degC` and `K`. The warmth, a
  year's mean, at which plants use half of the light, and the width of the logistic curve by which
  they use more of it where it is warmer.
- kept_species, species_area_power — FLOAT32, in `spp` and as an exponent. How many species, as an
  effective number, a square kilometer of wild ground can keep, and how that goes by its area. A
  great land is many such places (`ENVIRONMENT_MODEL.md`, "Biomes").
- species_loss_half_life, species_return_half_life — FLOAT32, in `y`. How long a place takes to lose
  half of the species that it has past what its ground can keep, and to have half of those it lacks
  come to it from the places life can pass from, where they live there.
- variety_power — FLOAT32, an exponent. How what grows wild goes by the share that a place has of the
  species its ground could keep.
- growth_gas — TABLE_ROW `resources.tsv`. The gas that what grows by the climate takes from the air,
  whose pressure on the ground its growth answers to (`molecular_weight` in `resources.tsv`).
- rain_resource — TABLE_ROW `resources.tsv`. What falls as rain, what the seas give the air and what
  fields draw from the ground (`ENVIRONMENT_MODEL.md`, "The water cycle").
- vapor_light_share — FLOAT32. Of the light that wet ground or a sea takes in, how much could lift
  water as vapor, before how warm the place is takes its part of it.
- return_sharpness — FLOAT32. How sharply what a land gives back of its rain turns from all of it,
  where rain is short, to what the light there can lift, where it isn't: Budyko's curve's one number.
- sea_reflectance, land_reflectance — FLOAT32. The share of the light on a sea and on wet ground that
  is thrown back.
- sea_freezing_temperature — FLOAT32, in `degC`. The warmth under which a sea gives the air nothing.
- air_shedding_rate — FLOAT32, in `1/y`. How many times a year an air sheds the water it holds.
- drainage_speed — FLOAT32, in `m/y`. How deep a layer of a ground's water drains to the sea in a
  year.
- rain_dispersion — FLOAT32. The dispersion of the water that rain leaves in a ground
  (`strata_resources.schema.md`).
- sea_exchange_speed — FLOAT32, in `m/y`. How deep a layer of a sea trades its gases with the air in a
  year (`sea_solubility` in `resources.tsv`).
- greenhouse_factor, greenhouse_exponent, greenhouse_crowding — FLOAT32. What an air's gases hold
  back of what the ground radiates, against what gets to space: for each gas, its
  `greenhouse_strength` times factor · *x*^exponent + crowding · *x*, *x* its kilograms over a square
  meter times the whole air's pressure in bar. One law for any air, fitted to Mars, to Venus and to
  a doubling of Earth's carbon dioxide.
- vapor_greenhouse_slope, vapor_greenhouse_temperature — FLOAT32, in `1/K` and `degC`. The same of
  the water in an air: slope · *x*^`greenhouse_exponent` for each degree that the world stands over
  the temperature, and nothing under it.
- haze_reflectance — FLOAT32. The share of a world's light that the thickest haze in its air throws
  back; a thinner one less, by its `haze_mass` (`resources.schema.md`). Venus's.
- warming_depth — FLOAT32, in `m`. How deep a layer of a world's seas and ground warms and cools with
  its air.
- sea_overturning_speed — FLOAT32, in `m/y`. How deep a layer of the sea changes places with the deep
  under it in a year, taking its warmth along.
- land_warming_ratio — FLOAT32. How much faster dry ground warms than a sea as warm as it.
- cold_warming_slope — FLOAT32, in `1/K`. How much faster a ground warms for each degree that it is
  colder than the mean of its world's.
- warming_loss — FLOAT32, in `1/K`. How much of what they grow fields, and what lives wild, lose for
  each degree that their land stands from the warmth they are fitted to, either way.
- field_gas_pressure, field_gas_response — FLOAT32, in `Pa` and as an exponent. The pressure of the
  `growth_gas` that the recipes of fields are written for, and how their yield follows it: as what a
  leaf takes up under it does, to this power, since some crops gain less than a leaf does.
- digging_coverage — FLOAT32, more than 1. How much ground digging shows for each unit of ground dug,
  the dug ground itself included (`EXPLORATION_MODEL.md`, "What is known of a place"). At 1 whoever digs blind
  would get ground no better than the average; a little more, and a little better than that.
- observing_coverage, observing_half_light — FLOAT, in `1/h`, and FLOAT32. How much an hour of
  observing adds to the coverage of a stratum open to the sky, where there is all the light that
  could tell more; and the light at which it adds half that. Light is the inverse square of the
  place's distance from its star, in AU, times the inverse of how far that square is from the
  observer's own (`EXPLORATION_MODEL.md`, "What will tell of a place"). Seeded so that thirty years of 2015's
  observing tell as much of Pallas as was known before any craft went near it.


## Notes

1. A pool is not a normalization constant and cannot be replaced by absolute per-facility
   values. Each facility draws a random subset of a shared set of keys sized by the log
   of the pool, and the overlap between two facilities' subsets is their shared content.
   That is why the fractions in `facilities.tsv` sum to more than 1, and why a facility
   cannot hold more diversity or information than the pool.
