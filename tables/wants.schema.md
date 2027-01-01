# Schema for wants.tsv

Each row is a want: what one individual of a population type draws to fill one of its needs
(`needs.tsv`) when nothing holds it back. A want of zero is no want, and a type has only the
needs it has rows for. Wants are universal, the same for a type in every polity: a want is a
saturation level, and what differs from place to place is what a population gets
(`POPULATION_MODEL.md`, "Needs").

A want's recipe is written as an operation's is (`operations.schema.md`, "Flow Fields"),
with its target lists and none of its driver lists. Each of the residents' deciles buys it
at local prices at what money is worth to it, its part its share of their head count in each life
stage times `stage_weights`: its existence wants as one bundle and each input of each other need's
`committed_share` of its part as a bundle of its own, from its money first, then the rest of each
input of each want and need with its share of the want's `spending_share` of what a unit of the
decile's shares fetches, the input's share by its value at the facility's long prices, its local
prices averaged over a decade, and its substitution group one input, valued at its members' soft
minimum, past the decile's part as it costs less, a want's without end and a need's as far as its
reach ("What a want is worth" in `POPULATION_MODEL.md`). What they buy of each input is a draw of its own in the facility's clear,
shared in a shortage with the operations', and what they give off follows what they drew.


## Table Data

- population — The population type (`populations.tsv`).
- need — The need it fills (`needs.tsv`). A type may fill one need with more than one want,
  one per unit its satisfiers come in.
- stage_weights — ARRAY[FLOAT], three values: how much of the want an individual of each life
  stage (young, adults, elders; `Enums.LifeStages`) draws, relative to the rates. Default
  `1;1;1`, and always for a need its type names per hour worked (`hourly_needs` in
  `populations.tsv`), whose rates are a working head's and whose hours weigh the life stages.
- cold_response — FLOAT32, per kelvin: how much more of the want, over its rates, each degree
  brings by which the days where the type lives fall short of its `heating_base_temperature`
  (`populations.tsv`), on average over the year: its level is 1 plus this times that. It moves what
  the want draws and its `spending_share` alike, both given here at no cold. A closed place has
  none. Blank: a want alike in every climate.
- heat_response — FLOAT32, per kelvin: as `cold_response`, for each degree by which those days stand
  over the type's `cooling_base_temperature` (`populations.tsv`). At most one of a type's wants has
  it, and how far that one is met spares its hours of work indoors what heat takes from them
  (`work_indoor_shares` in `populations.tsv`).
- spending_share — FLOAT32, what the want is worth at its level, as a share of what a decile spends
  past its existence wants where it buys every want whole: each input of what its committed share
  leaves of it is bought with this share, times that part, of what a unit of the decile's shares
  fetches, at whatever the input costs, past the want as it costs less. Blank for an existence
  want, which comes first. The shares are relative: a type's are scaled to sum to one. Where public
  provision buys part of a want, its share shrinks with what is left to the decile to buy, and the
  others take up what it no longer spends.
- committed_share — FLOAT32, under 1, the share of a need a decile buys before it spends at its
  discretion, what the type's poorest still hold to of it: each input of its committed part is a
  bundle of its own, bought after the decile's existence wants at up to what the part is worth to
  it, all of them short alike where its money can't cover them. Of what public provision leaves the
  decile to buy.
  Blank: none. Blank for an existence want, bought whole first, and for a want of a need whose tier
  is fulfillment, which has no committed part (`POPULATION_MODEL.md`, principle 7).
- public_share — FLOAT32, the share of the want that governments provide in ordinary times, which
  seeds each polity's provision of it, its public share, its government's lever
  (`FINANCIAL_MODEL.md`, "A government's taxes and transfers"): what its public provision buys for
  every decile alike, as far as the line of its government treasury's budget for it goes
  (`FINANCIAL_MODEL.md`, "The treasuries' budgets"); each decile buys the rest. Blank: none, a
  private want. An existence want takes none.
- spread — FLOAT32, how readily its substitution group's members stand in for one another: the
  share of what its cheapest member costs, for what it fills, over which their shares change
  e-fold. Wide where one form stands in for another only in part. Blank: 0.2.
- in_inventory, in_inventory_rates, in_inventory_groups, in_inventory_mixes — What it draws from
  inventory, at per-individual rates, and its substitution group: its members, each at the rate
  that fills the want alone and so standing in for the others at what it costs for what it fills,
  split among them by those costs over the want's `spread`, each weighed by its mix where they
  cost alike (`POPULATION_MODEL.md`, "Services, in person and virtual"). A blank mix is 1. A want
  has one group at most, its members in one unit. The rates default to
  `t/y`; a resource that is not mass carries its unit (`h/y` for a service, `h/h` for
  habitation, `MW` for electricity).
- in_inventory_hours — ARRAY[FLOAT] in `h/y`, one for each of `in_inventory`: the hours of an
  individual's own (`own_hours` in `populations.tsv`) that using what it draws of it takes at the
  want's level. They cost it nothing in money, but it weighs them beside the price, at what an hour
  left unfilled is worth to it (`unfilled_worth`, the same), so that what costs next to nothing is
  still bought less and less as its hours fill (`POPULATION_MODEL.md`, "Needs", the time a want
  takes). The members of a substitution group take the same hours, since each alone fills the want.
  All of a type's together take less than its own hours. Blank: none. Only a want of a need whose
  tier is fulfillment takes any, since what satisfies another need ends at its reach.
- in_atmos, in_atmos_rates — What it draws from the atmosphere, free where there is one and
  from inventory where the facility runs in closed cycle.
- out_inventory, out_inventory_rates; out_atmos, out_atmos_rates — What it gives off. Outputs
  follow the share of the want drawn.


## Notes

1. A want's inputs share a unit, or are goods counted by mass: the share of it drawn sums
   them by quantity. Satisfiers of one need in different units are separate wants. So are inputs
   that leave different things behind, as fuel does and the car that burns it, since each input is
   bought on its own and what the want gives off is counted to each by its quantity.
2. Base humans' existence want is their sustenance: food, water and air. Its food is one
   substitution group, crops, animal products, preserved foods or fresh foods one for one by the
   kilogram, so they eat the cheapest. Fresh and preserved foods and animal products are also a
   want of their own beyond subsistence, under nutrition, a need of wellbeing, so that past its level, the
   best-served polity's diet, more food buys little more, over its need's reach; the biowaste of
   the food is split between the two by mass.
3. Base humans' heating is 190 W a head of useful heat for cooking and hot water wherever they live,
   and some 100 W more for each degree of cold, the USA's of 2015, its offices', shops' and schools'
   share in it. Their electricity
   leaves out what warmed homes and water.
4. The rates are sizing: sustenance's food, water and air of the basket `URBAN_OPERATIONS` drew per
   person before the model; food beyond subsistence, goods, private cars and household electricity
   at the USA's consumption a head, the best-served polity's, since a want is a saturation level;
   healthcare and education at the flat of the cross-section of countries, where more stops buying
   longer lives or fewer births (`POPULATION_MODEL.md`, "Needs");
   and the other services at what the USA's households took of its seeded output per head, what
   firms bought apart.
5. Base humans' hours are what the USA's people gave each thing in 2015, rounded, from recall of its
   survey of time use: leisure its media and its outings, driving every trip by private car, goods
   and services the shopping, and travel the trips by air, rail and bus. The metaverse's rate is
   leisure's hours, an hour in it filling what an hour of any other leisure does.
6. Base humans' spending shares are each want's value per head at start prices, over the
   world's life stages in 2015, as a share of all but their existence want's.
7. Base humans' order is two wants, public administration, policing and the courts, which the
   state provides, and law and insurance, which households buy. Their public shares are about
   the most of each want any state provides in 2015: nearly all of public administration, nine
   tenths of schooling and a little less of health care, from recall.
8. Base humans' committed shares are what the poorest of the seeded nations, India, consumed
   of each want per head in 2015, in volume, over the want: from the International Comparison
   Program's consumption by purpose against the USA's; household electricity and private cars,
   which its purposes don't part from housing and transport, from their quantities; and the
   delivered utilities from India's households' part of what its utilities make.
