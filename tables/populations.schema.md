# Schema for populations.tsv

Each row is a population type: base humans, and the made, modified and virtual kinds a
game can come to hold. A type is numbers and one label. The model never asks what a type is,
only what it needs and how its numbers behave, and its label, `nonsentient`, is read only where
people are counted, so the columns below are the whole of a type's difference from another
(`POPULATION_MODEL.md`, "A population is what it needs" and "Kinds of population").

The `Default` row holds base humans' values, and another type inherits each that its own row
leaves blank (`POPULATION_MODEL.md`, "Kinds of population").


## Table Data

- nonsentient — BOOL, the label the societies in the game give a type with no wants for the needs
  of fulfillment, as servitors' are, `x` where it is held. A count reads it, and nothing else: the
  development panel's total counts the sentient, its types each listed as it unfolds, the
  nonsentient in parentheses, and every count a proxy gives takes `include_nonsentient`, true by
  default, for the GUI, a player or an AI to act on (`POPULATION_MODEL.md`, "Kinds of population").
- age_group_widths — ARRAY[FLOAT] in years, seven values: how long the type spends in each of its
  first seven age groups. The eighth, oldest age group has no upper bound. A population passes an
  age group's members on to the next as a life table at the age group's death rate has them leave
  it alive, one over its width where none die, which is the whole of aging, so the widths are what
  make a type long-lived or quick to age. A population's pace of aging divides its adults' and
  elders' widths. Base humans' age groups are 0-4, 5-14, 15-24, 25-39, 40-54, 55-64, 65-79 and 80+
  (`POPULATION_MODEL.md`, "Demographics").
- first_adult_age_group — INT32, the first age group whose members are adults. The age groups below it
  are the young, so a type with no youth, such as one made as an adult, has 0.
- first_elder_age_group — INT32, the first age group whose members are elders.
- birth_weights — ARRAY[FLOAT], eight values: the births per head of each age group, relative
  to the others. A population's fertility level scales them. Zero wherever an age group bears
  no children.
- starvation_rate — FLOAT32 per year: the deaths per head a year that the type suffers on top
  of its death rates with no life support at all. Going without life support kills on a time
  constant the type sets: weeks for a biological body, far longer for a machine.
- starvation_threshold — FLOAT32, between 0 and 1: the share of its life-support needs met
  below which the type starts to starve. Starvation rises with the square of the shortfall
  below it. Births fall as the share falls from 1 toward it, with the square of the shortfall
  over the gap between the two, to none at it (`POPULATION_MODEL.md`, "Demographics").
- store_time — FLOAT32 in days, default `14`: how long a decile's stores of each input of its
  existence last it at its level, its pantry and emergency kit; a decile that can buy no more
  draws on them, and fills them again over about that long. A game starts them full. `0` keeps
  none, as for the made, whose owner keeps them (`POPULATION_MODEL.md`, "Needs", a household's
  stores).

The next columns are the type's three slow responses (`POPULATION_MODEL.md`, "Demographics"). Each
moves a population's rates toward what its satisfaction of its needs implies: the rate it has
when they are met, times each satisfaction to the power of minus an elasticity, flat at the
want and steepest far below it. A positive elasticity raises the rate as the need goes short,
and a negative one lowers it. A population whose people hold their means unevenly (its
inequality, `facilities_populations.tsv`) takes the average over its deciles.

- heating_base_temperature — FLOAT32: the warmth of a day past which the type wants no heat, 18 °C
  for base humans, whose own heat and homes make up the rest. Blank for a type that none of its
  wants warms (`cold_response` in `wants.tsv`).
- cooling_base_temperature — FLOAT32: the warmth of a day under which the type wants no cooling,
  24 °C for base humans, near where people switch a machine on. Blank for a type that none of its
  wants cools (`heat_response` in `wants.tsv`).
- mortality_need — TABLE_ROW `needs.tsv`, the need whose satisfaction sets the death rates.
  Blank holds them at their seeds.
- served_mortalities — ARRAY[FLOAT] per year, eight values: each age group's deaths per head
  with the need met, at a frailty of one.
- mortality_elasticities — ARRAY[FLOAT], eight values: how steeply each age group's death rate
  rises as the need goes short, the exponent above. The young respond most.
- mortality_floor — FLOAT32, the satisfaction below which going further without kills no
  faster.
- mortality_response_time — FLOAT32 in years: how long the death rates take to move most of
  the way to what a changed satisfaction implies, the time constant of their relaxation.
- fertility_needs — ARRAY[TABLE_ROW] `needs.tsv`, the needs whose satisfactions set the
  fertility. Blank holds it at its seed. Base humans' are learning, whose lack raises it,
  and shelter, whose lack, crowding, lowers it.
- served_fertility — FLOAT32 per year, the fertility with the needs met, at a fecundity and a pace
  of aging of one: births per head, each weighted by `birth_weights`.
- fertility_elasticities — ARRAY[FLOAT], one for each of `fertility_needs`: how steeply the
  fertility moves as the need goes short, negative where it falls.
- fertility_floor — FLOAT32, the satisfaction below which going further without moves the
  fertility no further.
- fertility_response_time — FLOAT32 in years, as `mortality_response_time`, for the fertility.
- participation_needs — ARRAY[TABLE_ROW] `needs.tsv`, the needs whose satisfactions set the
  participation, the most of its able hours a population offers. Blank holds it at its seed.
  Default `HEALTH`: the sick work less.
- served_participation — FLOAT32, the participation with the needs met. Default `0.651`, the
  USA's seed, the best-served polity's.
- participation_elasticities — ARRAY[FLOAT], one for each of `participation_needs`: how
  steeply the participation moves as the need goes short, negative where it falls. Default
  `-0.15`.
- participation_floor — FLOAT32, the satisfaction below which going further without moves the
  participation no further. Default `0.01`.
- participation_response_time — FLOAT32 in years, as `mortality_response_time`, for the
  participation. Default `5 y`.
- premium — FLOAT32, more than 1: what the first units of a want are worth to the type over a unit at
  its level (`POPULATION_MODEL.md`, "What a want is worth"), holding money among them, its level a
  year of what its residents buy themselves. A decile pays no more than this times what its budget
  for a want would pay for a unit at its level, and buys past its level as the want costs less,
  without end for a want and as far as its need's reach for a need; what it holds is worth most
  where it holds no more than this's inverse of a year of its levels; and its last able hour given
  up to work asks this times its first (`facilities_populations.tsv`, the worth of time). Read as
  at most `100`, the most the step holds a bundle's first units to, and
  at least `4/3`, below which its draw would fall from all of it to nothing too sharply for the
  step to follow. Default `100`.
- work_resources — ARRAY[TABLE_ROW] `resources.tsv`, the kinds of work the type makes, each a
  resource an operation's recipe or staffing draws. Its hours are shared among them, each kind
  offered and paid at its own price (`POPULATION_MODEL.md`, "Kinds of work"). Default `LABOR`, the
  work done in person, which nearly every operation draws.
- work_half_temperatures — ARRAY[FLOAT] in `degC`, one for each of the type's `work_resources`: how
  warm it is where they work (`temperature`, `settlement_offset` and `working_offset` in
  `strata.tsv`, together) when heat takes half of what their hours make. Base humans' farm work, in
  the sun, stands lowest and work at a desk highest. Blank for a type that heat takes nothing from.
- work_temperature_spread — FLOAT32 in `K`: how gradual that is, the standard deviation of the
  cumulative normal curve by which heat takes more of an hour the warmer it is.
- work_indoor_shares — ARRAY[FLOAT] from 0 to 1, one for each of `work_half_temperatures`: how much
  of the work is done where a machine could cool it. Of that part, heat takes nothing as far as the
  type's want to be cooled is met (`heat_response` in `wants.tsv`).
- work_response_time — FLOAT32 in years, how long the type's people take to move their hours to a
  kind of work that pays better, as people change trades: a share moves at most its own size over
  this time. Read only where the type makes more than one kind. Servitors' is a year, an android
  being retasked faster than a person retrains. Default `5 y`.
- work_share_floor — FLOAT32 from 0 to 1, the least share of the type's hours each kind keeps, so a
  kind newly wanted can always draw some. Read only where the type makes more than one kind.
  Default `0.002`.
- work_stage_weights — ARRAY[FLOAT], three values, young, adults and elders: how much of a
  working head each member of a life stage counts as. Default `0;1;0.2`.
- work_hours — FLOAT32 in hours per year, the hours a working head works. A population's able
  hours are its weighted heads times these hours times its participation
  (`facilities_populations.tsv`), and staff on loan work them in full. How many of them its
  deciles offer follows what their time is worth to them (`facilities_populations.tsv`). Default `1800 h/y`.
- own_hours — FLOAT32 in hours per year, the hours each individual has for using what it buys
  (`in_inventory_hours` in `wants.tsv`): what sleep, its able hours of work and the care of itself
  and its home leave of the year. Able hours it doesn't work join them. Default `3000 h/y`; 0 for a
  type none of whose wants takes hours.
- unfilled_worth — FLOAT32, what the hours of its own it leaves unfilled are worth to it, beside the
  `spending_share` of its wants (`wants.tsv`): the worth is the same however few they are, so an
  hour of them is worth more the fewer. The hours of what it buys add to their wants' shares what
  they are worth at the wants' levels. The smaller it is, the nearer the type comes to filling all
  its hours before they hold what it buys, and the less it moves what those with hours to spare buy.
  Default `0.003`.
- hourly_needs — ARRAY[TABLE_ROW] `needs.tsv`, the needs whose level follows the hours the type
  works rather than its heads, such as a machine's power at work and the wear its refit makes good
  (`POPULATION_MODEL.md`, "Owned populations"). Their wants'
  rates are a working head's, one working `work_hours`, and are wanted by those who worked in
  the last interval, staff on loan at their full hours; where none did, the need counts as met.
  An owner offers its people's work at what an hour adds to these needs. Blank: none, every need
  following the heads, as base humans' do.

The next columns are the type's schooling, the years of school its people hold, gained by the
young and carried as they age, and what it makes of an hour (`POPULATION_MODEL.md`, "Productivity
and schooling"). An hour of a population at each kind of work it makes makes its type's factor
times what its workforce's years of schooling give at that kind past the reference, each kind's
returns by level of school its own (`schooling_returns` in `resources.tsv`); each operation draws
that work at its owner's technology (`labor_saving` in `operations.tsv`).

- schooling_need — TABLE_ROW `needs.tsv`, the need whose satisfaction gains the young their
  schooling. Blank: the type gains none and holds what it was seeded with. Default `LEARNING`.
- schooling_rates — ARRAY[FLOAT], eight values: the years of schooling each age group gains a
  year with the need met. The last age group, which has no width, gains none. An age group that
  gains holds what its people will carry out of it, since its people leave it at one rate however
  long they have been in it. Default `0;0.95;0.43;0;0;0;0;0`: 9.5 years by 15 and 13.8 by 25, what
  the USA's young held in 2015, from recall.
- schooling_elasticity — FLOAT32, how steeply the schooling gained falls as the need goes short:
  the rates times each decile's satisfaction of the need to this power, averaged over the
  deciles, as the slow responses average theirs. One gains in proportion to the need met. Default
  `0.27`, from recall: India's young, served about a fifth of the learning the USA's are, held
  about two thirds of their years.
- schooling_levels — ARRAY[FLOAT] in years: where each of the type's levels of school ends but
  the last, which has no end; each kind of work it makes names its return to a year in each level
  (`schooling_returns` in `resources.tsv`), so one more return than these values. Default `6;12`:
  primary to six years, secondary to twelve and tertiary past it.
- reference_schooling — FLOAT32 in years: the workforce's schooling at which an hour makes an hour
  of work at every kind, its people weighted as `work_stage_weights` counts them.
  Base humans' is where the hours the USA's plant draws of its workforce as seeded for 2015, its
  schooling spread over its deciles and its people sorted among the kinds of work by it, make an
  hour of work on average, what the recipes assume: above its mean of 13.57 years, since a return
  that compounds gives a spread more than its mean, and since the work done at a terminal, whose
  returns are steepest, makes more than an hour there. A made type holds no schooling and has none
  for its reference, so its hour makes its capability at each kind. Default `14.72 y`.

The next columns are a made type's capability at each kind of work it makes, what its owner's
technology lets an hour of it do there (`TECHNOLOGY_MODEL.md`, "What
the made can do"): its owner's mean level in the technologies the kind rests on
(`made_technologies` in `resources.tsv`) sets it along an S-curve, from almost nothing far short of
its parity level, through a person's hour there, to its ceiling. At rate r, a mean level L, a
parity level P and a ceiling C it is C / (1 + (C − 1) e^(−r (L − P))). Blank for a type that is
born, and for a made type whose hour does a person's wherever it works.

- parity_levels — ARRAY[FLOAT] in years, one for each of the type's `work_resources`: the level of
  the kind's technologies, in years past the state of the art at the start, at which an hour of the
  type does a person's of the reference schooling there.
- capability_ceilings — ARRAY[FLOAT], one for each of the type's `work_resources`: the most an hour
  of the type does at the kind, in persons' hours, the physical limit of that work for its body
  and mind. Above one.
- capability_rate — FLOAT32 a year: how fast its capability rises with its owner's level, its log
  rising by this for a year of progress far short of its parity level.

The next columns are a made type's: the good or service its individuals are made of until they
are commissioned where they will live (`POPULATION_MODEL.md`, "Owned populations"). Blank for a
type that is born.

- good — TABLE_ROW `resources.tsv`, the good a made type's individuals are made of, traded and
  moved as any good until its owner commissions them, or the service that instantiates one:
  capital commissions as many as their work would pay for, as it builds plant. Blank for a type
  that is born.
- good_qty — FLOAT32 in tonnes, or hours of a service: how much of its good one individual is made
  of, what a commissioning draws for each.
- commissioning_time — FLOAT32 in years: how long a commissioning of a type's room takes on its
  schedule, as a module's `build_time` is for its buildouts.

The last columns are the type's migration (`POPULATION_MODEL.md`, "Migration"): how readily its
people move among the places of a locus toward where their type is better served, as far as their
polities' borders let them (`players.tsv`, `immigration_openness` and
`emigration_openness`).

- mobility — FLOAT32 per year: the share of a population's people who move a year for each unit of
  the gap between its attractiveness, how well its needs are met, and its locus's prospect, the
  attractiveness of the places that let a mover in, where its border is open. Zero for a type that
  goes only where it is sent; an owned population of any type moves only as its owner sends it.
  Default `0`. Base humans' `0.03/y`, from recall: about a hundredth of a poorer place's people a
  year, at an open border, where its needs are met a third less than where they go.
- migration_weights — ARRAY[FLOAT], eight values: how readily each age group's people move,
  relative to one another. Needed where `mobility` is above zero. Base humans' are mostly young
  adults', their children with them, few of the old, from recall of the shape of the model schedule
  (Rogers and Castro).


## Notes

1. The number of age groups, eight, is the model's and not a type's (`POPULATION_MODEL.md`,
  "Demographics"). What a type sets is where its age groups fall in its own lifetime.
2. A population's own death rates, fertility, inequality, wealth, schooling and participation are
   state, seeded per facility in `facilities_populations.tsv`, and so are how
   unevenly its wages and its dividends reach its people. The death rates, fertility and
   participation then move as above; the wealth stays as it is through births and deaths, a death
   leaving its share to the survivors; the schooling moves with its people, the born holding none
   and the dead taking their age group's; and the inequality
   moves with how unevenly what the population is paid reaches it (`FINANCIAL_MODEL.md`, "The
   residents and inequality").
3. Base humans' response columns are fitted on the 2017 cross-section of
   countries, as a person's curve over each country's ten
   deciles, each holding what its governments pay alike and the rest at its inequality. The floors and response times are not fitted, and
   neither are the fertility's response to crowding, the participation's response and the
   schooling's, whose values are from recall, or the catch-up time, a guess.
4. What a type needs, and where it can live, are its wants (`wants.tsv`): room is the want of its
   shelter need, a draw on what its environments' housing makes, human habitation or machine space
   (`POPULATION_MODEL.md`, "Where populations live").
5. The GUI lists types in the table's order, so the sentient types come first and the nonsentient
   after every one of them, servitors before AI agents.
