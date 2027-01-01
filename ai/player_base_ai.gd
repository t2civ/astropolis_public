# player_base_ai.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name PlayerBaseAI
extends BaseAI

## Default AI for every player. A human player's runs too, and sets whatever its human leaves on
## auto (see [Proxy]).
##
## Each interval, at every player, it sets its treasuries' budget lines at their table seeds, those
## on auto filling what its human holds, a temporary patch until it weighs them, and has each
## treasury spend what its revenue gives it (FINANCIAL_MODEL.md, "Budgets").
##
## A polity's is its government (AI_ARCHITECTURE.md, "Who each AI is"). Once a year, on the year
## past, it decides:[br]
## - its taxes and transfers (FINANCIAL_MODEL.md, "A government's taxes and transfers");[br]
## - its border, moving its immigration openness (POPULATION_MODEL.md, "A government's border");[br]
## - what it has the makers of its strategic goods paid past their prices
## (TECHNOLOGY_MODEL.md).[br][br]
##
## Each interval it sets its provision, the share of each want it buys for all its residents alike,
## at wants.tsv's public_share, and watches for two emergencies:[br]
## - a crisis, its poorest decile suddenly short of a need its provision can buy, which it answers
## at once and past its revenue (FINANCIAL_MODEL.md, "A government in a crisis");[br]
## - a cut-off, its imports suddenly fallen and dear, through which it releases its reserves, and
## after which it holds reserves and keeps some of the plant built through it (FINANCIAL_MODEL.md,
## "A government cut off").
##
## To implement a custom player AI, extend this class and add
## [code]const OVERRIDE_AI := true[/code].[br][br]
##
## Strategy selections are in part declarative. Note that FacilityBaseAI is
## aware of all of its PlayerBaseAI strategies.


## Emitted when [member global_strategy] changes.
signal global_strategy_changed(strategy_id: int)
## Emitted when an entry in [member player_resource_strategies] changes.
signal player_resource_strategy_changed(resource_type: int, strategy_id: int)
## Emitted when an entry in [member player_facility_strategies] changes.
signal player_facility_strategy_changed(facility_id: int, strategy_id: int)
## Emitted when an entry in [member locus_strategies] changes.
signal locus_strategy_changed(locus_id: int, strategy_id: int)
## Emitted when an entry in [member counterparty_strategies] changes.
signal counterparty_strategy_changed(player_id: int, strategy_id: int)


## The player's grand strategic posture.
enum GlobalStrategies {
	## Starting / no-op stance; no special posture.
	NEUTRAL,
	## Pursue dominance across most sectors; accept high cost to maintain
	## primacy. Analog: post-WWII U.S. grand strategy.
	HEGEMONY,
	## Maintain rough parity with leading rivals; avoid overcommitment in any
	## single arena. Analog: classical European balance-of-power.
	BALANCING,
	## Maximize self-sufficiency in critical sectors; reduce dependency on
	## rivals. Analog: China's "dual circulation," Gaullist independence.
	AUTONOMY,
	## Pursue cooperation, joint ventures, and alliances; accept
	## interdependence. Analog: EU integration, multilateral institutions.
	INTEGRATION,
	## Maximize footprint and economic expansion; accept thinner margins.
	GROWTH,
	## Mature posture; optimize existing portfolio; minimize new commitments.
	## Analog: late-stage industrial economies.
	CONSOLIDATION,
	## Pursue flagship visible achievements over economic optimization.
	## Analog: Apollo program, Olympic hosting, national megaprojects.
	PRESTIGE,
	## Prioritize research, exploration, and knowledge production. Analog:
	## NASA / ESA mission selection, basic-research agencies.
	SCIENCE,
	## Treat all activity as profit-seeking; minimize non-economic missions.
	## Analog: SpaceX / Blue Origin business model.
	COMMERCIAL,
	## Prioritize long-term sustainability, biome health, and biodiversity
	## over output. Analog: green-economy / degrowth advocacy.
	STEWARDSHIP,
	## Pursue new loci and frontier development at high risk. Analog:
	## age-of-exploration powers, settler colonialism.
	EXPANSION,
	## Crisis posture; preserve core capabilities; accept losses elsewhere.
	## Analog: post-Soviet Russia, post-collapse states.
	SURVIVAL,
	## Late-stage extraction; maximize cash and dividends; minimize
	## reinvestment. Analog: private-equity strip, declining empires
	## monetizing colonies.
	HARVEST,
	N_BASE_GLOBAL_STRATEGIES,
}

## Per-resource player-level strategies — this is how the player wants the
## global market for the resource to look.
enum PlayerResourceStrategies {
	## No special player stance; traders apply their own per-resource
	## strategies independently.
	NEUTRAL,
	## Pursue market-share leadership in production and export; undercut
	## rivals if needed. Analog: Saudi Arabia in oil, China in rare earths.
	DOMINATE_SUPPLY,
	## Be the buyer-of-resort; lock in supply via long-term contracts.
	## Analog: China's commodity-securing diplomacy.
	DOMINATE_DEMAND,
	## Maintain reserves across the portfolio well beyond operational need.
	## Analog: U.S. Strategic Petroleum Reserve, national grain reserves.
	STRATEGIC_STOCKPILE,
	## Produce all internal needs domestically; avoid net imports. Analog:
	## food-security policy, semiconductor independence.
	SELF_SUFFICIENCY,
	## Treat the resource as a primary revenue source; maximize external
	## sales. Analog: petrostates.
	EXPORT_REVENUE,
	## Reduce exposure; phase out production and inventory. Analog: coal
	## divestment, fossil-fuel phase-out commitments.
	DIVEST,
	## Refuse to trade with specified counterparties. Analog: U.S.
	## semiconductor export controls.
	EMBARGO,
	## Buy to maintain a price floor; subsidize producers. Analog:
	## agricultural price supports, sovereign oil-purchase programs.
	PRICE_SUPPORT,
	## Release reserves or overproduce to depress price. Analog: Saudi oil
	## price wars, strategic-reserve releases.
	PRICE_SUPPRESS,
	## Watch closely without active intervention; reserve right to act later.
	## Analog: contingency planning.
	MONITOR,
	N_BASE_PLAYER_RESOURCE_STRATEGIES,
}

## Per-owned-facility player-level strategies — this is how the player views
## the role of each owned facility in the portfolio).
enum PlayerFacilityStrategies {
	## Let the facility's own AI determine its posture.
	NEUTRAL,
	## Showcase asset; priority resourcing and attention. Analog: corporate
	## flagship factory, prestige research center.
	FLAGSHIP,
	## High-growth, high-margin asset; reinvest aggressively. Analog:
	## BCG-matrix "star."
	STAR,
	## Mature profitable asset; optimize for cash extraction; minimal
	## reinvestment. Analog: BCG-matrix "cash cow."
	CASH_COW,
	## Uncertain prospect; monitor closely; willing to cut if it doesn't
	## perform. Analog: BCG-matrix "question mark."
	QUESTION_MARK,
	## Underperformer; candidate for divestiture or closure. Analog:
	## BCG-matrix "dog."
	DOG,
	## Maintain regardless of economics for sovereignty or presence reasons.
	## Analog: forward military bases, polar research stations.
	STRATEGIC_OUTPOST,
	## Sustained at a loss for political reasons; receives transfers from
	## rest of portfolio. Analog: state-owned enterprises kept alive for
	## employment or prestige.
	SUBSIDIZED,
	## Active wind-down; planned closure or sale. Analog: planned plant
	## closure.
	DIVEST,
	N_BASE_PLAYER_FACILITY_STRATEGIES,
}

## Per-locus player-level strategies. By convention id 0 is the no-op default.
## Add-on strategies begin at [code]N_BASE_LOCUS_STRATEGIES[/code].
enum LocusStrategies {
	## No special player stance toward this locus.
	NEUTRAL,
	## Concentrate new facility-building and resourcing here. Analog: Project
	## Apollo's Moon focus, Mars-first agencies.
	PRIORITY_DEVELOPMENT,
	## Maintain a footprint but don't grow it aggressively. Analog: minor
	## research outposts.
	SECONDARY_PRESENCE,
	## Treat the locus primarily as a resource source; extract aggressively.
	## Analog: colonial extractive economies.
	EXPLOIT,
	## Limit development for environmental or scientific reasons. Analog:
	## protected reserves, Antarctica-treaty-style scientific zones.
	CONSERVE,
	## Wind down all facilities on this locus; withdraw entirely.
	EXIT,
	N_BASE_LOCUS_STRATEGIES,
}

## Per-other-player strategies (diplomatic / trade posture). By convention
## id 0 is the no-op default. Add-on strategies begin at
## [code]N_BASE_COUNTERPARTY_STRATEGIES[/code].
enum CounterpartyStrategies {
	## No special stance toward this counterparty.
	NEUTRAL,
	## Preferred trading partner; willing to support via favorable terms or
	## joint ventures. Analog: NATO members, EU partners.
	ALLY,
	## Normal commercial relationship; treat as standard counterparty.
	PARTNER,
	## Compete actively; deny advantages where practical without open
	## hostility. Analog: U.S.–China economic competition.
	RIVAL,
	## Refuse to deal; pursue measures to harm their economy. Analog: Cold
	## War-era trade blocs.
	HOSTILE,
	## Comprehensive trade prohibition. Analog: U.S. sanctions on Iran, North
	## Korea.
	EMBARGOED,
	## Subordinate counterparty; provide support in exchange for political
	## alignment. Analog: patron-client state relationships.
	CLIENT,
	N_BASE_COUNTERPARTY_STRATEGIES,
}


## What [member environmental_aims] holds of an aim, in sim units.
enum Aims {
	AIM_LEVEL, ## The most its own are to give off a year, net of what they take; NAN until first read.
	AIM_CHANGE, ## How much of itself the level falls a year.
	AIM_WORTH, ## What it would give to have it met, a share of what its nation makes a year.
	AIM_START, ## The share of the first year's read that the level starts at.
	AIM_REACH, ## The most they have given off and taken back in a year, or the level where larger.
	AIM_MOST, ## The charge where they stand a whole reach past the level, by its last budget.
	AIM_GIVEN, ## What they give off a year, net of what they take, by its mean over about a year.
	AIM_RELEASED, ## What they had given off by its last interval, less what they had taken.
	AIM_LAST_READ, ## When its last budget read it, -INF before its game's first interval.
	AIM_LAST_RELEASE, ## What they had given off by then, less what they had taken.
	AIM_LAST_EXCHANGE, ## What they had given off and taken by then, together.
	N_AIMS,
}


## Grand-strategy definitions; index = [enum GlobalStrategies] value. A polity's border plans at
## [code]immigration_most[/code], the most of its free people a year its levels plan takes in while
## all the hours they offer are worked, where players.tsv seeds no law of its own
## (POPULATION_MODEL.md, "A government's border"). Its taxes and transfers read five keys
## (FINANCIAL_MODEL.md, "A government's taxes and transfers"):
## [code]reverse_tax_rate[/code], its reverse tax's rate a year, one closing a decile's shortfall
## within about a year; [code]reverse_tax_step[/code], how far a year its line rises, in years of
## its residents' wants, where its poorest decile met none of its needs;
## [code]wealth_tax_most[/code], the most a year its wealth tax levies, where the credit market lends
## none of what its residents save; and the wealth tax's threshold, past both
## [code]wealth_tax_years[/code] of a decile's wants and [code]wealth_tax_mean[/code] times their
## mean wealth, so that it falls on the better off however rich all of them are. An omitted key
## levies or pays none. Its answer to a crisis reads three (FINANCIAL_MODEL.md, "A government in a
## crisis"): [code]crisis_margin[/code], the share of a need its poorest decile goes without past
## what it went without of late that makes a crisis, none read where omitted;
## [code]relief_step[/code], how far the share of a short need its provision buys rises for each
## share of it its poorest have lost; and [code]relief_repay_years[/code], the years over which it
## repays what its relief borrowed. Its answer to a cut-off reads three (FINANCIAL_MODEL.md, "A
## government cut off"): [code]cut_off_imports[/code], the share of what it imported a year, by its
## value at the exchange's prices, under which what it imports over a month must fall to read a
## cut-off, none read where omitted; [code]cut_off_share[/code], most: the share of what it imports
## whose price at home must stand past what bringing more in costs over a month to read one, the
## share of what it imported as one began that must come back to end it, and the share of a cut-off
## a good must stand so priced through for it to count as cut off; and [code]kept_share[/code], the
## share of what it uses that it wants made at home of a good that a cut-off had it build plant for,
## taken up where that plant makes as large a share of what it then lacked, none kept where omitted.
## And how it keeps a foothold in its industries reads two (TECHNOLOGY_MODEL.md):
## [code]foothold_share[/code], the share of what it uses of each strategic good it wants made at
## home; and [code]support_most[/code], the most its law has its makers paid past their
## prices in a year, a share of what it makes.
static var global_strategy_defs: Array[Dictionary] = [
	{&"reverse_tax_rate": 1.0, &"reverse_tax_step": 1.0, &"wealth_tax_most": 0.05,
			&"wealth_tax_years": 3.0, &"wealth_tax_mean": 2.0,
			&"immigration_most": 0.005, &"crisis_margin": 0.1, &"relief_step": 1.0,
			&"relief_repay_years": 5.0, &"cut_off_imports": 0.3, &"cut_off_share": 0.5,
			&"kept_share": 0.25, &"foothold_share": 0.05, &"support_most": 0.005}, # NEUTRAL
	{}, # HEGEMONY
	{}, # BALANCING
	{}, # AUTONOMY
	{}, # INTEGRATION
	{}, # GROWTH
	{}, # CONSOLIDATION
	{}, # PRESTIGE
	{}, # SCIENCE
	{}, # COMMERCIAL
	{}, # STEWARDSHIP
	{}, # EXPANSION
	{}, # SURVIVAL
	{}, # HARVEST
]

## Per-resource player-level strategy definitions; index =
## [enum PlayerResourceStrategies] value.
static var player_resource_strategy_defs: Array[Dictionary] = [
	{}, # NEUTRAL
	{}, # DOMINATE_SUPPLY
	{}, # DOMINATE_DEMAND
	{}, # STRATEGIC_STOCKPILE
	{}, # SELF_SUFFICIENCY
	{}, # EXPORT_REVENUE
	{}, # DIVEST
	{}, # EMBARGO
	{}, # PRICE_SUPPORT
	{}, # PRICE_SUPPRESS
	{}, # MONITOR
]

## Per-owned-facility player-level strategy definitions; index =
## [enum PlayerFacilityStrategies] value.
static var player_facility_strategy_defs: Array[Dictionary] = [
	{}, # NEUTRAL
	{}, # FLAGSHIP
	{}, # STAR
	{}, # CASH_COW
	{}, # QUESTION_MARK
	{}, # DOG
	{}, # STRATEGIC_OUTPOST
	{}, # SUBSIDIZED
	{}, # DIVEST
]

## Per-locus player-level strategy definitions; index = [enum LocusStrategies]
## value.
static var locus_strategy_defs: Array[Dictionary] = [
	{}, # NEUTRAL
	{}, # PRIORITY_DEVELOPMENT
	{}, # SECONDARY_PRESENCE
	{}, # EXPLOIT
	{}, # CONSERVE
	{}, # EXIT
]

## Per-counterparty strategy definitions; index =
## [enum CounterpartyStrategies] value.
static var counterparty_strategy_defs: Array[Dictionary] = [
	{}, # NEUTRAL
	{}, # ALLY
	{}, # PARTNER
	{}, # RIVAL
	{}, # HOSTILE
	{}, # EMBARGOED
	{}, # CLIENT
]


## Member names persisted by save/load (interval timing inherited from BaseAI).
const PERSIST_PROPERTIES: Array[StringName] = [
	&"_last_interval",
	&"_next_interval",
	&"global_strategy",
	&"player_resource_strategies",
	&"player_facility_strategies",
	&"locus_strategies",
	&"counterparty_strategies",
	&"environmental_aims",
	&"observing_share",
	&"industry_supports",
	&"_reverse_tax_line",
	&"_next_budget",
	&"_read_time",
	&"_read_shortfall",
	&"_read_saving",
	&"_read_lent",
	&"_immigration_most",
	&"_read_span",
	&"_read_people",
	&"_read_arrived",
	&"_read_offered_hours",
	&"_read_worked_hours",
	&"_need_memories",
	&"_memory_span",
	&"_crisis_references",
	&"_crisis_values",
	&"_crisis_span",
	&"_need_reliefs",
	&"_relief_repay",
	&"_import_values",
	&"_import_span",
	&"_recent_imports",
	&"_recent_rationed",
	&"_cut_off_reference",
	&"_cut_off_span",
	&"_cut_off_shortfalls",
	&"_cut_off_capacities",
	&"_cut_off_rationed",
	&"_reserved",
	&"_kept",
	&"_support_rates",
	&"_makes",
	&"_uses",
	&"_read_used",
	&"_read_cost_gaps",
]

## The share of the way toward what a year's readings ask that a government's budget moves its
## wealth tax and its border, a legislature's step (FINANCIAL_MODEL.md, "A government's taxes and
## transfers").
const LEGISLATIVE_PACE := 0.5
## The time over which a government reads what its industries make and use to pay them by it, by its
## smoothed mean (TECHNOLOGY_MODEL.md).
const SUPPORT_READ_TIME := 0.25 * IVUnits.YEAR
## The time over which a government reads what its own give the strata to charge them by it, by its
## smoothed mean: a year, so that no season moves a charge (ENVIRONMENT_MODEL.md, "What people do to
## it").
const CHARGE_READ_TIME := IVUnits.YEAR
## How much further past its aim, as a share of the aim's reach, its own stand where a government
## charges them twice as much (ENVIRONMENT_MODEL.md, "What people do to it").
const CHARGE_DOUBLING := 0.2
## The least time a government's readings of what its own give off must span for its budget to move
## the laws it charges them by.
const AIM_LEAST_READ := 0.75 * BUDGET_PERIOD
## Time between a government's budgets.
const BUDGET_PERIOD := IVUnits.YEAR
## The ended quarters a government's budget reads its accounts over, a year.
const BUDGET_QUARTERS := 4
## The least time a government's readings of its people must span for its budget to move its
## border: its arrivals are published smoothed over a quarter, from none at the game's start, so a
## first budget that falls early in the first year would read too few.
const BORDER_LEAST_READ := 0.75 * BUDGET_PERIOD
## The poorest decile, whose needs a government's reverse tax answers.
const POOREST_DECILE := Proxy.N_DECILES - 1
## The span a government's memory of what its poorest decile went without reads over: short against
## its budget's year, so that a sudden fall stands out of a slow drift (FINANCIAL_MODEL.md, "A
## government in a crisis").
const CRISIS_MEMORY := IVUnits.YEAR / 4.0
## The least time a government's memory of its people must span before it reads a crisis against
## it: a year, its people's normal, past the game's first, which is its seeds' catch-up.
const KNOWN_NORMAL := BUDGET_PERIOD
## The longest a crisis's relief lasts, a supplementary budget's year: past it, its standing
## policy, which its budget moves, answers what its people still go without.
const RELIEF_SPAN := BUDGET_PERIOD
## The span a government's memory of what it imports of each good reads over (FINANCIAL_MODEL.md, "A
## government cut off"): a year, its trade's normal, against which a cut-off's months stand out.
const IMPORT_MEMORY := IVUnits.YEAR
## The span its reading of what it imports now averages over: a month, the trade statistics it
## reads, long against the weeks between one delivery and the next.
const RECENT_IMPORTS := 30.0 * IVUnits.DAY
## The tag in resources.tsv of a good whose industry a government keeps a foothold in.
const TAG_STRATEGIC := &"strategic"


static var _table_n_rows := IVTableData.table_n_rows
static var _item_transfers_paid := -1
static var _item_reverse_tax_paid := -1
static var _item_public_provision_paid := -1
static var _seeded_public_shares: PackedFloat64Array # by want, its provision in ordinary times
static var _want_needs: PackedInt32Array # by want
static var _want_populations: PackedInt32Array # by want
static var _provided_needs: PackedInt32Array # the needs its provision can buy, the wellbeing tier's
static var _goods: PackedInt32Array # traded at a locus's market, which a cut-off stops


var proxy: PlayerProxy


# *****************************************************************************
# persisted

## Grand strategic posture. See [enum GlobalStrategies].
var global_strategy := 0
## Per-resource strategies. See [enum PlayerResourceStrategies].
var player_resource_strategies: PackedInt32Array
## Per-facility strategies keyed by [member FacilityProxy.facility_id]. Absent
## is the same as "NEUTRAL". See [enum PlayerFacilityStrategies].
var player_facility_strategies: Dictionary[int, int]
## Per-locus strategies keyed by [member LocusProxy.locus_id]. Absent is the same
## as "NEUTRAL". See [enum LocusStrategies].
var locus_strategies: Dictionary[int, int]
## Per-counterparty strategies keyed by [member PlayerProxy.player_id]. Absent
## is the same as "NEUTRAL". See [enum CounterpartyStrategies].
var counterparty_strategies: Dictionary[int, int]
## A polity's aims for what its own give the strata, keyed by resource_type (ENVIRONMENT_MODEL.md,
## "What people do to it"): each read by [enum Aims]. A resource with none keeps the charge it has.
## Use [method set_environmental_aim].
var environmental_aims: Dictionary[int, PackedFloat64Array] = {}
## The share of its programs' money that an agency spends on observing, the rest of it on research
## (EXPLORATION_MODEL.md, "What will tell of a place"). NAN is its seed's. See
## [method get_observing_share].
var observing_share := NAN
## By resource_type, what a polity's government has the makers of a good paid for a unit of it past
## its price, so that the nation keeps a foothold in the industry; 0.0 for none and empty before its
## first interval (TECHNOLOGY_MODEL.md). See [method get_industry_support].
var industry_supports := PackedFloat64Array()

# *****************************************************************************
# persisted

var _reverse_tax_line := 0.0 # in years of its residents' wants
var _next_budget := -INF # when its next budget comes, -INF before its first interval
var _read_time := 0.0 # what its readings since its last budget span, in seconds
var _read_shortfall := 0.0 # its poorest decile's share of its needs gone without, times time
var _read_saving := 0.0 # what its residents saved, in money
var _read_lent := 0.0 # what the credit market lent of their money
var _immigration_most := NAN # its levels plan's most a year, its law; NAN before its first init
var _read_span := 0.0 # what its readings of its people since its last budget span, in seconds
var _read_people := 0.0 # its free people times time, in person-seconds
var _read_arrived := 0.0 # its free people's arrivals
var _read_offered_hours := 0.0 # the hours its free residents could work
var _read_worked_hours := 0.0 # the hours they worked
var _need_memories := PackedFloat64Array() # its poorest's shortfall of each need, over CRISIS_MEMORY
var _memory_span := 0.0 # the time its memory spans, in seconds
var _crisis_references := PackedFloat64Array() # each need's memory as a crisis began; empty if none
var _crisis_values := PackedFloat64Array() # what each need's wants cost a second as it began
var _crisis_span := 0.0 # how long its crisis has lasted, in seconds
var _need_reliefs := PackedFloat64Array() # what a crisis adds to each need's wants' public shares
var _relief_repay := 0.0 # what it repays a year of what its treasury owes after a crisis
var _import_values := PackedFloat64Array() # each good's imports a second, at the exchange's prices
var _import_span := 0.0 # the time its memory of its imports spans, in seconds
var _recent_imports := 0.0 # its imports of goods a second over RECENT_IMPORTS, at the same prices
var _recent_rationed := 0.0 # the share of them priced past bringing more in, over RECENT_IMPORTS
var _cut_off_reference := 0.0 # its memory of its imports, summed, as a cut-off began
var _cut_off_span := 0.0 # how long its cut-off has lasted, in seconds
var _cut_off_shortfalls := PackedFloat64Array() # what it used of each good past what its plant made
		# as a cut-off began; empty if none
var _cut_off_capacities := PackedFloat64Array() # what its plant made of each good as it began
var _cut_off_rationed := PackedFloat64Array() # how long each good has stood rationed through it
var _reserved := PackedByteArray() # 1 for a good it holds a reserve of since a cut-off
var _kept := PackedByteArray() # 1 for a good whose plant built through a cut-off it keeps
var _support_rates := PackedFloat64Array() # what its law pays for a unit where a foothold is made
var _makes := PackedFloat64Array() # what it makes of each industry's good a second, smoothed
var _uses := PackedFloat64Array() # what it uses of it a second, smoothed
var _read_used := PackedFloat64Array() # what it used of it since its last budget
var _read_cost_gaps := PackedFloat64Array() # what making all it used at home costs past its price

# *****************************************************************************

var _need_shortfalls := PackedFloat64Array() # its poorest's shortfall of each need, this interval
var _need_values := PackedFloat64Array() # what each need's wants cost a second at the long prices
var _free_types := PackedByteArray() # 1 for a population type it has free people of
var _rest_share := NAN # what its government treasury's seeded lines leave its transfers
var _relief_rate := 0.0 # what it borrows a year for relief, or repays where below nothing
var _rationed_share := 0.0 # the share of what it imports, by value, priced past bringing it in
var _imported := 0.0 # its memory of its imports, summed
var _rationed := PackedByteArray() # 1 for a good priced past bringing it in at any of its places


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _init() -> void:
	super()
	var n_resources: int = _table_n_rows[&"resources"]
	player_resource_strategies.resize(n_resources)
	if _item_transfers_paid == -1:
		_item_transfers_paid = IVTableData.db_find(&"line_items", &"unique_type",
				Enums.UniqueLineItems.TRANSFERS_PAID)
		_item_reverse_tax_paid = IVTableData.db_find(&"line_items", &"unique_type",
				Enums.UniqueLineItems.REVERSE_TAX_PAID)
		_item_public_provision_paid = IVTableData.db_find(&"line_items", &"unique_type",
				Enums.UniqueLineItems.PUBLIC_PROVISION_PAID)
		var wants_table: Dictionary[StringName, Variant] = IVTableData.db_tables[&"wants"]
		_want_needs = wants_table[&"need"]
		_want_populations = wants_table[&"population"]
		var public_shares: PackedFloat32Array = wants_table[&"public_share"]
		_seeded_public_shares = PackedFloat64Array(Array(public_shares))
		var tiers: PackedInt64Array = IVTableData.db_tables[&"needs"][&"tier"]
		for want in _seeded_public_shares.size():
			if (is_nan(_seeded_public_shares[want])
					or tiers[_want_needs[want]] == Enums.NeedTiers.NEED_TIER_EXISTENCE):
				_seeded_public_shares[want] = 0.0
		for need in tiers.size():
			if tiers[need] == Enums.NeedTiers.NEED_TIER_WELLBEING:
				_provided_needs.append(need)
		var trade_classes: PackedInt64Array = IVTableData.db_tables[&"resources"][&"trade_class"]
		for resource_type in trade_classes.size():
			if trade_classes[resource_type] == Enums.TradeClasses.TRADE_CLASS_LOCUS:
				_goods.append(resource_type)


func _clear_for_destruction() -> void:
	proxy = null


func bind_proxy(proxy_: Proxy) -> void:
	proxy = proxy_ as PlayerProxy


func ai_init() -> void:
	if is_nan(_immigration_most): # a new game's
		_immigration_most = _get_seeded_immigration_most()
		_seed_environmental_aims()


func process_ai_interval(delta: float) -> void:
	_read_residents(delta)
	_decide_relief(delta)
	_decide_cut_off(delta)
	_pay_industries(delta)
	_charge_by_aims(delta)
	_run_budget(_last_interval)
	_author_budget_shares()
	_author_budget_targets()
	_author_public_shares()
	_author_reserves()
	_author_taxes()


# ******************************** PUBLIC API *********************************

## Sets the most this polity wants its own to give the strata of [param resource_type] in a year,
## less what they take back: from [param start], a share of what they give off in the first year it
## reads, falling by [param change] of itself a year, and [param worth], a share of what its nation
## makes in a year, it would give to have it met, above nothing. Its charge on the resource follows
## it from then on (ENVIRONMENT_MODEL.md, "What people do to it"). proxy thread only!
func set_environmental_aim(resource_type: int, start: float, change: float, worth: float) -> void:
	assert(is_finite(start) and is_finite(change) and worth > 0.0)
	var aim := PackedFloat64Array()
	aim.resize(Aims.N_AIMS)
	aim[Aims.AIM_LEVEL] = NAN
	aim[Aims.AIM_CHANGE] = change
	aim[Aims.AIM_WORTH] = worth
	aim[Aims.AIM_START] = start
	aim[Aims.AIM_RELEASED] = proxy.get_environmental_release(resource_type)
	environmental_aims[resource_type] = aim
	_read_environmental_aim(resource_type, _last_interval)


## Returns [member observing_share], or its seed in players.tsv where nothing has set it.
func get_observing_share() -> float:
	if !is_nan(observing_share):
		return observing_share
	var seeds: PackedFloat32Array = IVTableData.db_tables[&"players"][&"observing_share"]
	var player_type := IVTableData.get_row(proxy.name)
	return seeds[player_type] if player_type != -1 else 0.0


## Returns the goods it wants a foothold in the industry of, resources.tsv rows: those tagged
## strategic and those whose plant, built through a cut-off, it keeps.
func get_industries() -> PackedInt32Array:
	var goods: PackedInt32Array = _tag_resources.get(TAG_STRATEGIC, PackedInt32Array())
	if !_kept.has(1):
		return goods
	goods = goods.slice(0)
	for resource_type in _kept.size():
		if _kept[resource_type] == 1 and !goods.has(resource_type):
			goods.append(resource_type)
	return goods


## Returns what the makers of a unit of [param resource_type] are paid past its price
## ([member industry_supports]).
func get_industry_support(resource_type: int) -> float:
	return industry_supports[resource_type] if resource_type < industry_supports.size() else 0.0


# ***************************** INTERNAL PRIVATE ******************************

# Sets its treasuries' budget lines from their table seeds (FINANCIAL_MODEL.md, "Budgets"): a
# polity's government treasury's appropriation of each of its agencies, its residents' public
# provision and its public research (TECHNOLOGY_MODEL.md, "Research"), and each treasury's funding
# of each facility it owns, those on auto filling what its human's held lines of the same treasury
# leave. A line no table seeds has no share, so a nation's facility borrows for itself what it lacks
# (PlayerProxy.budget_shares). TEMPORARY PATCH: each line is its table seed, read again each
# interval so a line its human returns to auto goes back to it, until the AI weighs its lines.
func _author_budget_shares() -> void:
	const PLAYER_CLASS_AGENCY := Enums.PlayerClasses.PLAYER_CLASS_AGENCY
	const PLAYER_CLASS_COMPANY := Enums.PlayerClasses.PLAYER_CLASS_COMPANY
	var appropriations_paid := IVTableData.db_find(&"line_items", &"unique_type",
			Enums.UniqueLineItems.APPROPRIATIONS_PAID)
	var public_provision_paid := IVTableData.db_find(&"line_items", &"unique_type",
			Enums.UniqueLineItems.PUBLIC_PROVISION_PAID)
	var public_research_paid := IVTableData.db_find(&"line_items", &"unique_type",
			Enums.UniqueLineItems.PUBLIC_RESEARCH_PAID)
	var appropriation_shares: PackedFloat32Array = (
			IVTableData.db_tables[&"players"][&"appropriation_share"])
	var provision_shares: PackedFloat32Array = IVTableData.db_tables[&"players"][&"provision_share"]
	var research_shares: PackedFloat32Array = IVTableData.db_tables[&"players"][&"research_share"]
	var funding_items: Array[int] = [
		IVTableData.db_find(&"line_items", &"unique_type",
				Enums.UniqueLineItems.GOVERNMENT_FUNDING_PAID),
		IVTableData.db_find(&"line_items", &"unique_type",
				Enums.UniqueLineItems.CORPORATE_FUNDING_PAID),
	]
	var funding_shares: PackedFloat32Array = IVTableData.db_tables[&"facilities"][&"funding_share"]
	var has_residual := proxy.player_class != PLAYER_CLASS_AGENCY
	# What relief borrows goes to its provision, and what it repays comes out of its rest: the
	# government's other lines keep what its revenue gives them.
	var budget := proxy.get_revenue_budget(Enums.Accounts.ACCOUNT_GOVERNMENT)
	var target := budget + _relief_rate
	var government_scale := budget / target if _relief_rate != 0.0 and target > 0.0 else 1.0
	for account in funding_items.size():
		var keys := PackedInt32Array()
		var seeds := PackedFloat64Array()
		if account == Enums.Accounts.ACCOUNT_GOVERNMENT:
			for agency in Proxy.proxy_bus.player_proxies:
				if (agency == proxy or agency.polity != proxy
						or agency.player_class != PLAYER_CLASS_AGENCY):
					continue
				var player_type := IVTableData.get_row(agency.name)
				if player_type != -1 and appropriation_shares[player_type] >= 0.0:
					keys.append(Utils.get_line_item_key(appropriations_paid, agency.player_id))
					seeds.append(appropriation_shares[player_type])
			var own_type := IVTableData.get_row(proxy.name)
			if own_type != -1 and provision_shares[own_type] >= 0.0:
				keys.append(Utils.get_line_item_key(public_provision_paid))
				seeds.append(provision_shares[own_type])
			if own_type != -1 and research_shares[own_type] >= 0.0:
				keys.append(Utils.get_line_item_key(public_research_paid))
				seeds.append(research_shares[own_type])
		for facility in proxy.facilities:
			var facility_type := IVTableData.get_row(facility.name)
			if facility_type == -1 or !(funding_shares[facility_type] >= 0.0):
				continue
			var facility_proxy := facility as FacilityProxy
			var is_owner := proxy.player_class != PLAYER_CLASS_COMPANY
			if account == Enums.Accounts.ACCOUNT_CORPORATE:
				is_owner = (proxy.player_class != PLAYER_CLASS_AGENCY
						and facility_proxy.public_sector < 1.0)
			if !is_owner:
				continue
			keys.append(Utils.get_line_item_key(funding_items[account], facility_proxy.facility_id))
			seeds.append(funding_shares[facility_type])
		if account == Enums.Accounts.ACCOUNT_GOVERNMENT:
			var seed_sum := 0.0
			for i in seeds.size():
				seed_sum += seeds[i]
				seeds[i] *= government_scale
				if _relief_rate > 0.0 and keys[i] == _item_public_provision_paid:
					seeds[i] += _relief_rate / target
			_rest_share = maxf(1.0 - seed_sum, 0.0)
		var held_shares := PackedFloat64Array()
		var is_any_held := false
		for key in keys:
			var is_held := proxy.is_budget_share_held(key)
			is_any_held = is_any_held or is_held
			held_shares.append(proxy.get_budget_share(key) if is_held else NAN)
		var shares := seeds
		if is_any_held:
			shares = Utils.get_filled_budget_shares(seeds, held_shares, has_residual)
		for i in keys.size():
			proxy.set_budget_share(keys[i], shares[i])


# Has each of its treasuries spend what its revenue gives it (see PlayerProxy.set_budget_target),
# its government treasury past it by what its relief borrows, or short of it by what it repays.
func _author_budget_targets() -> void:
	for account in Enums.Accounts.size():
		var target := NAN
		var budget := proxy.get_revenue_budget(account)
		if account == Enums.Accounts.ACCOUNT_GOVERNMENT and _relief_rate != 0.0 and budget >= 0.0:
			target = maxf(budget + _relief_rate, 0.0)
		proxy.set_budget_target(account, target)


# Sets a polity's provision each interval (see PlayerProxy.set_public_share): each want's share at
# wants.tsv's public_share, and while a crisis lasts past it by what the crisis adds to its need,
# never past all of it ([method _decide_relief]).
func _author_public_shares() -> void:
	if proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY:
		return
	for want in _seeded_public_shares.size():
		var share := _seeded_public_shares[want]
		if _need_reliefs.size() > _want_needs[want]:
			share = minf(share + _need_reliefs[_want_needs[want]], 1.0)
		proxy.set_public_share(want, share)


# Sets its directive for each good it holds a reserve of ([method _decide_cut_off]), a stockpile,
# which its facilities hold sized to what they import (see FacilityBaseAI), but while a cut-off
# lasts, when it releases them; and takes it from a good it holds none of.
func _author_reserves() -> void:
	const NEUTRAL := PlayerResourceStrategies.NEUTRAL
	const STRATEGIC_STOCKPILE := PlayerResourceStrategies.STRATEGIC_STOCKPILE
	var is_cut_off := !_cut_off_shortfalls.is_empty()
	for resource_type in player_resource_strategies.size():
		var strategy := player_resource_strategies[resource_type]
		var is_reserved := resource_type < _reserved.size() and _reserved[resource_type] == 1
		if is_reserved and !is_cut_off:
			strategy = STRATEGIC_STOCKPILE
		elif strategy == STRATEGIC_STOCKPILE:
			strategy = NEUTRAL
		if strategy == player_resource_strategies[resource_type]:
			continue
		player_resource_strategies[resource_type] = strategy
		player_resource_strategy_changed.emit(resource_type, strategy)


# Reads, over [param delta], how much of their needs its residents' poorest decile went without,
# what its residents saved and what the credit market lent of their money, and its free people, their
# arrivals and the hours they offered and worked: the year's statistics its budget answers
# ([method _decide_taxes], [method _decide_border]). A polity's residents at every place it holds,
# each place's poorest decile weighed by what its wants cost.
func _read_residents(delta: float) -> void:
	if (proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY
			or !proxy.administrative_center):
		return
	var n_needs: int = _table_n_rows[&"needs"]
	_need_shortfalls.resize(n_needs)
	_need_shortfalls.fill(0.0)
	_need_values.resize(n_needs)
	_need_values.fill(0.0)
	_free_types.resize(_table_n_rows[&"populations"])
	_free_types.fill(0)
	var want := 0.0
	var short := 0.0
	for place in _get_places():
		for population_type in _table_n_rows[&"populations"]:
			if !_is_free(place, population_type):
				continue
			_free_types[population_type] = 1
			for need in n_needs:
				var value := place.get_population_want_value(population_type, need)
				if !(value > 0.0):
					continue
				var need_short := value * maxf(1.0 - place.get_population_decile_satisfaction(
						population_type, need, POOREST_DECILE), 0.0)
				want += value
				short += need_short
				_need_values[need] += value
				_need_shortfalls[need] += need_short
		_read_saving += place.get_population_saving() * delta
		_read_lent += place.get_population_lending() * delta
		for population_type in _table_n_rows[&"populations"]:
			if !_is_free(place, population_type):
				continue
			_read_people += (place.get_population_number(population_type)
					- place.get_population_owned_number(population_type)) * delta
			_read_arrived += place.get_population_arrival_rate(population_type) * delta
			_read_offered_hours += place.get_population_offered_hours(population_type) * delta
			_read_worked_hours += place.get_population_worked_hours(population_type) * delta
	if want > 0.0:
		_read_time += delta
		_read_shortfall += short / want * delta
	_read_span += delta
	for need in n_needs:
		_need_shortfalls[need] = (_need_shortfalls[need] / _need_values[need]
				if _need_values[need] > 0.0 else NAN)


# Answers a crisis as a government does, at once and past its revenue (FINANCIAL_MODEL.md, "A
# government in a crisis"): while one lasts ([method _read_crisis]) its provision's shares stand
# past their seeds, and after it the treasury repays what it borrowed. Held at its seeds, it answers
# none.
func _decide_relief(delta: float) -> void:
	const ACCOUNT_GOVERNMENT := Enums.Accounts.ACCOUNT_GOVERNMENT
	const READING_DEBT := FacilityProxy.CreditReadings.READING_DEBT
	_relief_rate = 0.0
	if (proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY
			or !proxy.administrative_center or held_at_seeds):
		_crisis_references.clear()
		_need_reliefs.clear()
		_relief_repay = 0.0
		return
	var def := global_strategy_defs[global_strategy]
	var margin: float = def.get(&"crisis_margin", INF)
	var was_crisis := !_crisis_references.is_empty()
	_read_crisis(delta, margin)
	var budget := proxy.get_revenue_budget(ACCOUNT_GOVERNMENT)
	var debt := proxy.get_treasury_credit_reading(ACCOUNT_GOVERNMENT, READING_DEBT)
	if !_crisis_references.is_empty():
		var step: float = def.get(&"relief_step", 0.0)
		var added := 0.0
		for need in _provided_needs:
			var before := _crisis_references[need]
			if is_nan(before) or is_nan(_need_shortfalls[need]):
				continue
			_need_reliefs[need] = maxf(_need_reliefs[need],
					step * (_need_shortfalls[need] - before))
			added += _get_added_share(need) * _crisis_values[need]
		_relief_rate = added * IVUnits.YEAR
		return
	if was_crisis:
		_need_reliefs.clear()
		var years: float = def.get(&"relief_repay_years", 0.0)
		_relief_repay = (debt / years if years > 0.0 else INF) if debt > 0.0 else 0.0
	if !(_relief_repay > 0.0):
		return
	if !(debt > 0.0):
		_relief_repay = 0.0
		return
	if !(budget > 0.0) or is_nan(_rest_share) or !(delta > 0.0):
		return
	_relief_rate = -minf(minf(_relief_repay, _rest_share * budget), debt * IVUnits.YEAR / delta)


# Reads, over [param delta], what its poorest decile went without of each need its provision can buy
# against its memory of what it went without over [constant CRISIS_MEMORY], and begins or ends a
# crisis, [param margin] past that memory being one (FINANCIAL_MODEL.md, "A government in a
# crisis"). [member _crisis_references] is empty where none lasts.
func _read_crisis(delta: float, margin: float) -> void:
	if _need_memories.size() != _need_shortfalls.size():
		_need_memories = _need_shortfalls.slice(0)
		_memory_span = 0.0
		return
	_memory_span += delta
	var is_crisis := !_crisis_references.is_empty()
	var begins := false
	var recovered := true
	for need in _provided_needs:
		var shortfall := _need_shortfalls[need]
		if is_nan(shortfall):
			continue
		if is_crisis:
			var before := _crisis_references[need]
			recovered = recovered and (is_nan(before) or shortfall <= before + margin / 2.0)
		elif _memory_span >= KNOWN_NORMAL and shortfall - _need_memories[need] > margin:
			begins = true
	if begins:
		_crisis_references = _need_memories.slice(0)
		_crisis_values = _need_values.slice(0)
		_crisis_span = 0.0
		_need_reliefs.resize(_need_shortfalls.size())
		_need_reliefs.fill(0.0)
	elif is_crisis:
		_crisis_span += delta
		if recovered or _crisis_span >= RELIEF_SPAN:
			_crisis_references.clear()
	var weight := (1.0 - exp(-delta / CRISIS_MEMORY) if _memory_span >= CRISIS_MEMORY
			else delta / _memory_span)
	for need in _need_memories.size():
		var shortfall := _need_shortfalls[need]
		if is_nan(shortfall):
			continue
		var memory := _need_memories[need]
		_need_memories[need] = (shortfall if is_nan(memory)
				else memory + (shortfall - memory) * weight)


# What a crisis adds to the public share of [param need]'s wants of the population types it has
# free people of, their mean, each want weighed alike: what it adds past each seed, never past all
# of the want.
func _get_added_share(need: int) -> float:
	var added := 0.0
	var n_wants := 0
	for want in _seeded_public_shares.size():
		if _want_needs[want] != need or _free_types[_want_populations[want]] == 0:
			continue
		var standing := _seeded_public_shares[want]
		added += minf(standing + _need_reliefs[need], 1.0) - standing
		n_wants += 1
	return added / n_wants if n_wants > 0 else 0.0


# Answers a cut-off as a government does (FINANCIAL_MODEL.md, "A government cut off"), from what it
# imports ([method _read_imports]): begins or ends one, and as one ends, chooses the goods it holds
# a reserve of and those whose plant it keeps ([method _decide_industries]). Held at its seeds, it
# reads none, and holds and keeps nothing.
func _decide_cut_off(delta: float) -> void:
	if (proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY
			or !proxy.administrative_center or held_at_seeds):
		_cut_off_shortfalls.clear()
		_cut_off_capacities.clear()
		_cut_off_rationed.clear()
		_reserved.clear()
		_kept.clear()
		return
	var def := global_strategy_defs[global_strategy]
	var fall: float = def.get(&"cut_off_imports", 0.0)
	var share: float = def.get(&"cut_off_share", INF)
	_read_imports(delta)
	var n_resources: int = _table_n_rows[&"resources"]
	var places := _get_places()
	if _cut_off_shortfalls.is_empty():
		if (_import_span < KNOWN_NORMAL or !(_recent_imports < fall * _imported)
				or !(_recent_rationed > share)):
			return
		_cut_off_reference = _imported
		_cut_off_span = 0.0
		_cut_off_shortfalls.resize(n_resources)
		_cut_off_shortfalls.fill(0.0)
		_cut_off_capacities.resize(n_resources)
		_cut_off_capacities.fill(0.0)
		_cut_off_rationed.resize(n_resources)
		_cut_off_rationed.fill(0.0)
		for place in places:
			for resource_type in _goods:
				var capacity := place.get_inventory_production_capacity(resource_type)
				_cut_off_capacities[resource_type] += capacity
				_cut_off_shortfalls[resource_type] += maxf(
						place.get_inventory_use(resource_type) - capacity, 0.0)
		return
	_cut_off_span += delta
	for resource_type in _goods:
		if _rationed[resource_type] == 1:
			_cut_off_rationed[resource_type] += delta
	if !(_recent_imports > share * _cut_off_reference) or _recent_rationed > share:
		return
	var kept_share: float = def.get(&"kept_share", INF)
	if _reserved.size() != n_resources:
		_reserved.resize(n_resources)
		_reserved.fill(0)
		_kept.resize(n_resources)
		_kept.fill(0)
	for resource_type in _goods:
		var shortfall := _cut_off_shortfalls[resource_type]
		if !(shortfall > 0.0) or !(_cut_off_rationed[resource_type] > share * _cut_off_span):
			continue
		_reserved[resource_type] = 1
		var capacity := 0.0
		for place in places:
			capacity += place.get_inventory_production_capacity(resource_type)
		if capacity - _cut_off_capacities[resource_type] > kept_share * shortfall:
			_kept[resource_type] = 1
	_cut_off_shortfalls.clear()
	_cut_off_capacities.clear()
	_cut_off_rationed.clear()


# Reads, over [param delta], what it imports of each good into its memories, over [constant
# IMPORT_MEMORY] and [constant RECENT_IMPORTS], and which goods imports aren't reaching, priced at
# home past what bringing more in costs (PRODUCTION_MODEL.md, "The band: what a unit costs and what
# it fetches"). A good counts as rationed where any of its places rations it.
func _read_imports(delta: float) -> void:
	var n_resources: int = _table_n_rows[&"resources"]
	if _import_values.size() != n_resources:
		_import_values.resize(n_resources)
		_import_values.fill(0.0)
		_import_span = 0.0
		_recent_imports = 0.0
		_recent_rationed = 0.0
	_rationed.resize(n_resources)
	_rationed.fill(0)
	_import_span += delta
	var weight := (1.0 - exp(-delta / IMPORT_MEMORY) if _import_span >= IMPORT_MEMORY
			else delta / _import_span)
	var recent_weight := (1.0 - exp(-delta / RECENT_IMPORTS) if _import_span >= RECENT_IMPORTS
			else delta / _import_span)
	var places := _get_places()
	var imports_now := 0.0
	var rationed := 0.0
	_imported = 0.0
	for resource_type in _goods:
		var value := 0.0
		for place in places:
			var market := place.market
			var price := market.get_price(resource_type, proxy.player_id) if market else NAN
			var imports := place.get_inventory_trade_in_rate(resource_type)
			if imports > 0.0 and price > 0.0:
				value += imports * price
			var local := place.get_inventory_local_price(resource_type)
			var landed := place.get_inventory_replacement_cost(resource_type)
			if local > landed or (is_inf(landed) and local >= 0.0):
				_rationed[resource_type] = 1
		imports_now += value
		var memory := _import_values[resource_type]
		memory += (value - memory) * weight
		_import_values[resource_type] = memory
		_imported += memory
		if _rationed[resource_type] == 1:
			rationed += memory
	_recent_imports += (imports_now - _recent_imports) * recent_weight
	_rationed_share = rationed / _imported if _imported > 0.0 else 0.0
	_recent_rationed += (_rationed_share - _recent_rationed) * recent_weight


# Decides its taxes, its border, and the laws it pays its industries and charges its own by once a
# [constant BUDGET_PERIOD] at [param time], the first a time in the period after its first
# interval: every polity's budget on a clock from the game's start would move every polity's
# policies in one interval each year, at a quarter's turn.
func _run_budget(time: float) -> void:
	if _next_budget == -INF:
		_next_budget = Utils.get_next_grid_time(time, BUDGET_PERIOD,
				Utils.draw_uniform([draw_seed, &"budget"]))
		for resource_type in environmental_aims:
			_read_environmental_aim(resource_type, time)
		return
	if time < _next_budget:
		return
	while _next_budget <= time:
		_next_budget += BUDGET_PERIOD
	_decide_taxes()
	_decide_border()
	_decide_industries()
	_decide_charges(time)


# Moves a polity's taxes as its government's budget does once a year, on the year past
# (FINANCIAL_MODEL.md, "A government's taxes and transfers"): its reverse tax's line, which only
# rises, and its wealth tax. Held at its seeds, it moves neither.
func _decide_taxes() -> void:
	const TAX_WEALTH := PlayerProxy.Taxes.TAX_WEALTH
	var center := proxy.administrative_center
	if proxy.player_class == Enums.PlayerClasses.PLAYER_CLASS_POLITY and center and !held_at_seeds:
		var def := global_strategy_defs[global_strategy]
		if _read_time > 0.0:
			var step: float = def.get(&"reverse_tax_step", 0.0)
			_reverse_tax_line += (step * _read_shortfall / _read_time
					* (1.0 - _get_reverse_tax_take(center)))
		if _read_saving > 0.0:
			var most: float = def.get(&"wealth_tax_most", 0.0)
			var idle := clampf(1.0 - _read_lent / _read_saving, 0.0, 1.0)
			var rate := proxy.wealth_tax_rate
			proxy.set_tax(TAX_WEALTH, rate + LEGISLATIVE_PACE * (most * idle - rate),
					proxy.wealth_tax_threshold)
	_read_time = 0.0
	_read_shortfall = 0.0
	_read_saving = 0.0
	_read_lent = 0.0


# Moves a polity's border as its government's levels plan does once a year, on the year past
# (POPULATION_MODEL.md, "A government's border"): its immigration openness, toward what would have
# brought the year's planned intake. Where no one arrived, or its readings span less than [constant
# BORDER_LEAST_READ], it holds its law, and held at its seeds it moves nothing. Its emigration
# openness stays where it is.
func _decide_border() -> void:
	var center := proxy.administrative_center
	if (proxy.player_class == Enums.PlayerClasses.PLAYER_CLASS_POLITY and center and !held_at_seeds
			and _read_span >= BORDER_LEAST_READ and _read_arrived > 0.0
			and _read_offered_hours > 0.0):
		var planned := (_immigration_most * _read_worked_hours / _read_offered_hours
				* _read_people / IVUnits.YEAR)
		var openness := proxy.immigration_openness
		var wanted := minf(openness * planned / _read_arrived, 1.0)
		proxy.set_border(openness + LEGISLATIVE_PACE * (wanted - openness),
				proxy.emigration_openness)
	_read_span = 0.0
	_read_people = 0.0
	_read_arrived = 0.0
	_read_offered_hours = 0.0
	_read_worked_hours = 0.0


# Reads, over [param delta], what a polity's places make and use of each good it wants a foothold
# in, and how far making it at home from new plant costs past its price, and has its makers paid by
# that what its law gives them (TECHNOLOGY_MODEL.md): its rate for a unit where
# they make its foothold, twice that where they make none and nothing where they make twice as much.
func _pay_industries(delta: float) -> void:
	if proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY or held_at_seeds:
		return
	var n_resources: int = _table_n_rows[&"resources"]
	if _makes.size() != n_resources:
		industry_supports.resize(n_resources)
		_support_rates.resize(n_resources)
		_makes.resize(n_resources)
		_uses.resize(n_resources)
		_read_used.resize(n_resources)
		_read_cost_gaps.resize(n_resources)
	var goods := get_industries()
	var kept := exp(-delta / SUPPORT_READ_TIME)
	for resource_type in goods:
		_makes[resource_type] *= kept
		_uses[resource_type] *= kept
	for place in _get_places():
		for resource_type in goods:
			var used := place.get_inventory_use(resource_type)
			_makes[resource_type] += (place.get_inventory_production_rate(resource_type)
					* (1.0 - kept))
			_uses[resource_type] += used * (1.0 - kept)
			_read_used[resource_type] += used * delta
			var gap := (place.get_inventory_long_run_marginal_cost(resource_type)
					- maxf(place.get_inventory_local_price(resource_type), 0.0))
			if gap > 0.0 and is_finite(gap):
				_read_cost_gaps[resource_type] += gap * used * delta
	for resource_type in goods:
		var foothold := _get_foothold(resource_type) * _uses[resource_type]
		industry_supports[resource_type] = (_support_rates[resource_type]
				* maxf(2.0 - _makes[resource_type] / foothold, 0.0) if foothold > 0.0 else 0.0)


# Moves the rate at which a polity's law pays the makers of each good it wants a foothold in past
# its price, as its budget does once a year, toward what making it at home cost past the price over
# the year past (TECHNOLOGY_MODEL.md). The most that all of it can cost is held
# to a share of what the nation makes, the industries that cost least served first. Held at its
# seeds, it moves none.
func _decide_industries() -> void:
	if (proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY or held_at_seeds
			or _support_rates.is_empty()):
		return
	var costs := PackedFloat64Array()
	costs.resize(_support_rates.size())
	var industries: Array[int] = []
	for resource_type in get_industries():
		var used := _read_used[resource_type]
		var wanted := _read_cost_gaps[resource_type] / used if used > 0.0 else 0.0
		_support_rates[resource_type] += (LEGISLATIVE_PACE
				* (wanted - _support_rates[resource_type]))
		# As the industry grows its pay a unit falls, so that no more than a foothold's is ever paid.
		costs[resource_type] = _support_rates[resource_type] * _get_foothold(resource_type) * used
		if costs[resource_type] > 0.0:
			industries.append(resource_type)
	industries.sort_custom(func(a: int, b: int) -> bool: return costs[a] < costs[b])
	var support_most: float = global_strategy_defs[global_strategy].get(&"support_most", 0.0)
	var left := support_most * maxf(proxy.get_financials_gross_output_lfq(), 0.0)
	for resource_type in industries:
		var cost := costs[resource_type]
		if cost > left:
			_support_rates[resource_type] *= left / cost
		left -= minf(cost, left)
	_read_used.fill(0.0)
	_read_cost_gaps.fill(0.0)


# The share of what it uses of [param resource_type] that a polity wants made at home.
func _get_foothold(resource_type: int) -> float:
	var def := global_strategy_defs[global_strategy]
	var is_kept := resource_type < _kept.size() and _kept[resource_type] == 1
	return def.get(&"kept_share" if is_kept else &"foothold_share", 0.0)


# Reads, over [param delta], what a polity's own give the strata of each resource it has an aim for,
# and charges them by how far that stands past the aim's level: the most the charge can be a whole
# reach past it, and half as much for each [constant CHARGE_DOUBLING] of the reach nearer or beyond
# (ENVIRONMENT_MODEL.md, "What people do to it"). Held at its seeds, it moves no charge.
func _charge_by_aims(delta: float) -> void:
	if (proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY or held_at_seeds
			or !(delta > 0.0)):
		return
	var kept := exp(-delta / CHARGE_READ_TIME)
	for resource_type in environmental_aims:
		var aim := environmental_aims[resource_type]
		var released := proxy.get_environmental_release(resource_type)
		var rate := (released - aim[Aims.AIM_RELEASED]) / (delta / IVUnits.YEAR)
		aim[Aims.AIM_RELEASED] = released
		aim[Aims.AIM_GIVEN] = aim[Aims.AIM_GIVEN] * kept + rate * (1.0 - kept)
		var reach := aim[Aims.AIM_REACH]
		if !(reach > 0.0):
			continue
		var past := minf((aim[Aims.AIM_GIVEN] - aim[Aims.AIM_LEVEL]) / reach, 1.0)
		proxy.set_environmental_charge(resource_type,
				aim[Aims.AIM_MOST] * pow(2.0, (past - 1.0) / CHARGE_DOUBLING))


# Moves the law a polity charges by for each resource it has an aim for, as its budget does once a
# year, on the year past (ENVIRONMENT_MODEL.md, "What people do to it"): the aim's level, its reach,
# and the most the charge can be, by which a whole reach past the level costs what it would give.
# Its first year's reading only takes the aim. Held at its seeds, it moves none.
func _decide_charges(time: float) -> void:
	if (proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY or held_at_seeds
			or environmental_aims.is_empty()):
		return
	var made := proxy.get_financials_gross_output_lfq()
	for resource_type in environmental_aims:
		var aim := environmental_aims[resource_type]
		var span := time - aim[Aims.AIM_LAST_READ]
		if span < AIM_LEAST_READ:
			continue
		var years := span / IVUnits.YEAR
		var given_off := -aim[Aims.AIM_LAST_RELEASE]
		var exchanged := -aim[Aims.AIM_LAST_EXCHANGE]
		_read_environmental_aim(resource_type, time)
		given_off = (given_off + aim[Aims.AIM_LAST_RELEASE]) / years
		exchanged = (exchanged + aim[Aims.AIM_LAST_EXCHANGE]) / years
		var level := aim[Aims.AIM_LEVEL]
		if is_nan(level):
			level = aim[Aims.AIM_START] * given_off
			aim[Aims.AIM_GIVEN] = given_off
		else:
			level -= aim[Aims.AIM_CHANGE] * absf(level) * years
		aim[Aims.AIM_LEVEL] = level
		var reach := maxf(maxf(aim[Aims.AIM_REACH], exchanged), absf(level))
		aim[Aims.AIM_REACH] = reach
		aim[Aims.AIM_MOST] = aim[Aims.AIM_WORTH] * maxf(made, 0.0) / reach if reach > 0.0 else 0.0


func _read_environmental_aim(resource_type: int, time: float) -> void:
	var aim := environmental_aims[resource_type]
	aim[Aims.AIM_LAST_READ] = time
	aim[Aims.AIM_LAST_RELEASE] = proxy.get_environmental_release(resource_type)
	aim[Aims.AIM_LAST_EXCHANGE] = proxy.get_environmental_exchange(resource_type)


# Sets a polity's taxes each interval, so that one its human returns to auto goes back to its AI's
# and each threshold follows the residents' means: at their seeds where the AI is held; else its
# wealth tax at its rate past [code]wealth_tax_years[/code] of its residents' wants and
# [code]wealth_tax_mean[/code] times their mean wealth, and its reverse tax at
# [code]reverse_tax_rate[/code] short of its line, each turned into a share of their mean wealth.
func _author_taxes() -> void:
	const TAX_WEALTH := PlayerProxy.Taxes.TAX_WEALTH
	const TAX_REVERSE := PlayerProxy.Taxes.TAX_REVERSE
	var center := proxy.administrative_center
	if proxy.player_class != Enums.PlayerClasses.PLAYER_CLASS_POLITY or !center:
		return
	if held_at_seeds:
		var row := IVTableData.get_row(proxy.name)
		if row == -1:
			return
		var players_table: Dictionary[StringName, Variant] = IVTableData.db_tables[&"players"]
		var wealth_tax_rates: PackedFloat32Array = players_table[&"wealth_tax_rate"]
		var wealth_tax_thresholds: PackedFloat32Array = players_table[&"wealth_tax_threshold"]
		var reverse_tax_rates: PackedFloat32Array = players_table[&"reverse_tax_rate"]
		var reverse_tax_thresholds: PackedFloat32Array = players_table[&"reverse_tax_threshold"]
		proxy.set_tax(TAX_WEALTH, wealth_tax_rates[row], wealth_tax_thresholds[row])
		proxy.set_tax(TAX_REVERSE, reverse_tax_rates[row], reverse_tax_thresholds[row])
		return
	var years := _get_free_years_of_wants()
	if !(years > 0.0):
		return
	var def := global_strategy_defs[global_strategy]
	var wealth_tax_years: float = def.get(&"wealth_tax_years", INF)
	var wealth_tax_mean: float = def.get(&"wealth_tax_mean", 0.0)
	proxy.set_tax(TAX_WEALTH, proxy.wealth_tax_rate,
			maxf(wealth_tax_years / years, wealth_tax_mean))
	var reverse_tax_rate: float = def.get(&"reverse_tax_rate", 0.0)
	if !(_reverse_tax_line > 0.0):
		reverse_tax_rate = 0.0
	proxy.set_tax(TAX_REVERSE, reverse_tax_rate, _reverse_tax_line / years)


# What a head of its free residents at every place it holds has, in years of their wants: the means
# its taxes' thresholds are set in. Nothing where none holds anything.
func _get_free_years_of_wants() -> float:
	var wealth := 0.0
	var year_cost := 0.0
	for place in _get_places():
		for population_type in _table_n_rows[&"populations"]:
			if !_is_free(place, population_type):
				continue
			var years := place.get_population_years_of_wants(population_type)
			if !(years > 0.0):
				continue
			var type_wealth := place.get_population_wealth(population_type)
			wealth += type_wealth
			year_cost += type_wealth / years
	return wealth / year_cost if year_cost > 0.0 else 0.0


# Its facilities that house people: a polity's, the places its residents live.
func _get_places() -> Array[FacilityProxy]:
	var places: Array[FacilityProxy] = []
	for facility in proxy.facilities:
		var place := facility as FacilityProxy
		if place and place.get_population_number(-1) > 0.0:
			places.append(place)
	return places


# The share of what [param center]'s government treasury passed on over the last year that its
# reverse tax took; all of it where it passed nothing on, since then it has nothing to pay one
# from.
func _get_reverse_tax_take(center: FacilityProxy) -> float:
	var reverse := 0.0
	var passed := 0.0
	var reverses := center.get_financials_accounting_history(_item_reverse_tax_paid)
	var transfers := center.get_financials_accounting_history(_item_transfers_paid)
	for q in mini(BUDGET_QUARTERS, reverses.size()):
		reverse += reverses[-1 - q]
		passed += reverses[-1 - q] + transfers[-1 - q]
	if !(passed > 0.0):
		return 1.0
	return clampf(reverse / passed, 0.0, 1.0)


# Its levels plan's most a year at the game's start (POPULATION_MODEL.md, "A government's border"):
# its players.tsv seed, or its strategy's [code]immigration_most[/code] where the tables seed none.
func _get_seeded_immigration_most() -> float:
	var row := IVTableData.get_row(proxy.name)
	if row != -1:
		var seeds: PackedFloat32Array = IVTableData.db_tables[&"players"][&"immigration_most"]
		if !is_nan(seeds[row]):
			return seeds[row]
	var def := global_strategy_defs[global_strategy]
	return def.get(&"immigration_most", 0.0)


# Takes its aims at the game's start, environmental_aims.tsv's rows for it.
func _seed_environmental_aims() -> void:
	var row := IVTableData.get_row(proxy.name)
	if row == -1:
		return
	var aims_table: Dictionary[StringName, Variant] = IVTableData.db_tables[&"environmental_aims"]
	var players: PackedInt32Array = aims_table[&"player"]
	var resources: PackedInt32Array = aims_table[&"resource"]
	var levels: PackedFloat32Array = aims_table[&"level"]
	var changes: PackedFloat32Array = aims_table[&"change"]
	var worths: PackedFloat32Array = aims_table[&"worth"]
	for aim in players.size():
		if players[aim] == row:
			set_environmental_aim(resources[aim], levels[aim], changes[aim], worths[aim])


# True if [param center] has free people of [param population_type], whose means are their own.
func _is_free(center: FacilityProxy, population_type: int) -> bool:
	return (center.get_population_number(population_type)
			> center.get_population_owned_number(population_type))
