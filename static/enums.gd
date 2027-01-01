# enums.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name Enums
extends Object

## Astropolis-wide enums shared across server, proxy, and table-driven code.


## Generic 'type' enums may be used and re-used in different contexts.
enum Types {
	ALL,
	EX_PLANET_SPACE,
	MOONS,
	OFF_HOMEWORLD,
	PLANETOIDS,
	PLANETS,
}


## Identifies a resource that code finds without its name, for presentation only (such as
## the development "power" statistic); no mechanic treats it differently. Each member must
## exist exactly once in resources.tsv.
enum UniqueResources {
	ELECTRICITY,
}


## Tags in modules.tsv ([code]unique_type[/code]), each on one row. No code reads them yet.
enum UniqueModules {
	CONSTRUCTION_YARDS,
}


## Tags in operations.tsv ([code]unique_type[/code]), each on exactly one row: the renewable-power
## operations, which code finds by them (operations.schema.md).
enum UniqueOperations {
	SOLAR_POWER,
	WIND_POWER,
	HYDROPOWER,
	TIDAL_POWER,
}


## Identifies a line item with unique internal (hard-coded) mechanics, booked
## directly from engine code (not referenced by operations.tsv or
## facility_classes.tsv). Each member must exist exactly once in line_items.tsv.
enum UniqueLineItems {
	OPERATION_MAINTENANCE,
	MODULE_MAINTENANCE,
	ADMINISTRATION,
	STAFFING,
	RESEARCH_DEVELOPMENT,
	TRADING_GAINS,
	TRADING_LOSSES,
	EXCHANGE_FEES,
	EXCHANGE_TAKE_REVENUE,
	EXCHANGE_TAKE_COGS,
	EXCHANGE_CLEARING_GAINS,
	DEFAULT_PENALTIES,
	DEFAULT_COMPENSATION,
	DISPOSAL_GAINS,
	DISPOSAL_LOSSES,
	SETTLEMENT_RECEIPTS,
	SETTLEMENT_PAYMENTS,
	PL_SETTLEMENTS,
	PL_PAYMENTS,
	FEES_PAID,
	BONDS_POSTED,
	BONDS_RELEASED,
	COMPENSATION_RECEIPTS,
	DAMAGES_PAID,
	EXCHANGE_TAKE_RECEIVED,
	EXCHANGE_TAKE_PAID,
	CASH,
	BOND_ESCROW,
	FIXED_ASSETS,
	INCOME_TAX,
	TAX_REVENUE,
	TAX_PAID,
	TAX_RECEIVED,
	RESIDENT_RECEIPTS,
	WAGES_PAID,
	PAYOUTS_PAID,
	GOVERNMENT_PAYOUTS_RECEIVED,
	FUNDING_RECEIVED,
	GOVERNMENT_FUNDING_PAID,
	GOVERNMENT_CASH,
	CORPORATE_CASH,
	CORPORATE_PAYOUTS_RECEIVED,
	CORPORATE_FUNDING_PAID,
	APPROPRIATIONS_RECEIVED,
	APPROPRIATIONS_PAID,
	TRANSFERS_PAID,
	DIVIDENDS_PAID,
	DEBT,
	BORROWED,
	REPAID,
	INTEREST_PAID,
	INTEREST_EXPENSE,
	GOVERNMENT_DEBT,
	GOVERNMENT_BORROWED,
	GOVERNMENT_REPAID,
	GOVERNMENT_INTEREST_PAID,
	INTEREST_TAX_RECEIVED,
	CORPORATE_DEBT,
	CORPORATE_BORROWED,
	CORPORATE_REPAID,
	CORPORATE_INTEREST_PAID,
	GOVERNMENT_GRANTED,
	CORPORATE_GRANTED,
	APPROPRIATION_LAPSES_RECEIVED,
	APPROPRIATION_LAPSES_PAID,
	PAYROLL_TAX_PAID,
	PAYROLL_TAX_RECEIVED,
	WEALTH_TAX_RECEIVED,
	DIVIDEND_TAX_RECEIVED,
	LOANS_RECEIVABLE,
	LOANS_PAYABLE,
	LOANS_MADE,
	LOANS_COLLECTED,
	LOAN_PROCEEDS,
	LOANS_REPAID,
	INTEREST_RECEIVED,
	PUBLIC_PROVISION_RECEIPTS,
	PUBLIC_PROVISION_PAID,
	TARIFFS_PAID,
	TARIFFS_RECEIVED,
	KEEP,
	OWNED_WORK,
	OWNED_WORK_COGS,
	OWNED_STAFF_RECEIPTS,
	REVERSE_TAX_PAID,
	PUBLIC_RESEARCH_RECEIPTS,
	PUBLIC_RESEARCH_PAID,
	STORAGE_RENT,
	ENVIRONMENTAL_CHARGES_PAID,
	ENVIRONMENTAL_CHARGES_RECEIVED,
}

## Where a resource trades (the [code]trade_class[/code] column of [code]resources.tsv[/code]);
## a resource with none can't be traded. How it is held and moved is its storage class's.
enum TradeClasses {
	TRADE_CLASS_LOCUS, ## Traded at its locus's market.
	TRADE_CLASS_CYBER, ## Traded at the solar-system-wide cyber market.
}

## What a resource's quantity is (the [code]quantity_kind[/code] column of
## [code]resources.tsv[/code]): matter, or what is gone once it is not used. The GUI shows each
## kind in units of its own.
enum QuantityKinds {
	QUANTITY_KIND_MASS, ## Matter, counted by mass.
	QUANTITY_KIND_ENERGY, ## Energy, as electricity.
	QUANTITY_KIND_TIME, ## Hours of work, service or habitation.
	QUANTITY_KIND_COMPUTE, ## Operations of compute.
	QUANTITY_KIND_MASS_DISTANCE, ## Mass moved over a distance, as freight.
	QUANTITY_KIND_MASS_TIME, ## Mass held over a time, as storage space.
	QUANTITY_KIND_ENERGY_DISTANCE, ## Energy moved over a distance, as transmission.
	QUANTITY_KIND_ENERGY_TIME, ## Energy held over a time, as electricity storage.
	QUANTITY_KIND_ALLOWANCE, ## Leave to give a mass of something to a stratum.
	QUANTITY_KIND_ENERGY_ALLOWANCE, ## Leave to set energy free as heat.
}

## Locus stratum that receives a resource's disposed-of surplus (the
## [code]disposal_sink[/code] column of [code]resources.tsv[/code]).
enum DisposalSinks {
	DISPOSAL_SINK_ATMOSPHERE,
	DISPOSAL_SINK_SURFACE,
}

## Top-level kind of a [PlayerProxy] (state polity, space agency, or
## private company).
enum PlayerClasses {
	PLAYER_CLASS_POLITY,
	PLAYER_CLASS_AGENCY,
	PLAYER_CLASS_COMPANY,
}

## Life stage of a population type's age groups: what wants, work, reports and targets read,
## however the type cuts its age groups (the [code]first_adult_age_group[/code] and
## [code]first_elder_age_group[/code] columns of [code]populations.tsv[/code]; see
## POPULATION_MODEL.md, "Demographics").
enum LifeStages {
	LIFE_STAGE_YOUNG,
	LIFE_STAGE_ADULT,
	LIFE_STAGE_ELDER,
}

## A population's knobs: what medicine, culture or a player changes about how it lives and renews
## itself, each a factor of one where it lives by its type's rates (POPULATION_MODEL.md,
## "Demographics", the knobs).
enum PopulationKnobs {
	## How fast its adults and elders pass their age groups against its type's widths. Its births
	## and its adults' schooling a year go with it, so that it moves how long its people live and
	## work and not how many children or how much schooling each has.
	POPULATION_KNOB_PACE_OF_AGING,
	## A factor on its type's death rates with its needs met, at every age.
	POPULATION_KNOB_FRAILTY,
	## A factor on its type's fertility with its needs met.
	POPULATION_KNOB_FECUNDITY,
}

## Tier of a need (the [code]tier[/code] column of [code]needs.tsv[/code]): what going without
## it does and how fast. The residents secure their existence first (POPULATION_MODEL.md,
## "Needs").
enum NeedTiers {
	NEED_TIER_EXISTENCE,
	NEED_TIER_WELLBEING,
	NEED_TIER_FULFILLMENT,
}

## Process category that determines how an operation's run is decided (see
## operations.schema.md, operation_group).
enum OperationGroup {
	OPERATION_GROUP_PRODUCTION,
	OPERATION_GROUP_EXCHANGE,
	OPERATION_GROUP_DONT_PROCESS, # dev/debug
}

## What a kind of chance event strikes (the [code]strikes[/code] column of
## [code]events.tsv[/code]), and so what is counted to say how often one comes.
enum EventTargets {
	EVENT_TARGET_PLANT, ## Each separate plant of a facility's modules.
	EVENT_TARGET_TECHNOLOGY, ## Each technology, over the progress of its state of the art.
	EVENT_TARGET_PEOPLE, ## Each of a population type at a locus.
	EVENT_TARGET_FIELDS, ## Each separate place of a land, for what its fields yield.
}

## What an operation does in the light (the [code]light_role[/code] column of
## [code]operations.tsv[/code]): which share of an interval it runs in, sunlight or shade, and so
## what it makes of a resource that has a shade form. Blank, it runs the same in light and shade.
enum LightRoles {
	LIGHT_ROLE_SOLAR, ## Makes only in sunlight, drawing shade to pair with what it makes.
	LIGHT_ROLE_PEAKER, ## Runs in sunlight and in shade apart.
	LIGHT_ROLE_STORAGE, ## Moves what it draws in sunlight into the shade.
}

## Financial statement that a [code]line_items.tsv[/code] line item is reported on.
## Drives quarter behavior: income and cash-flow leaves are flows (reset at quarter
## rollover); balance leaves are stocks (run).
enum StatementTypes {
	STATEMENT_INCOME,
	STATEMENT_CASH_FLOW,
	STATEMENT_BALANCE,
}

## Balance-sheet classification of a [code]line_items.tsv[/code] balance leaf, routing
## it into the assets, liabilities, or equity subtotal. Unused for flow (income and
## cash-flow) leaves.
enum BalanceClasses {
	BALANCE_CLASS_ASSET,
	BALANCE_CLASS_LIABILITY,
	BALANCE_CLASS_EQUITY,
}

## Account a [code]line_items.tsv[/code] line item belongs to: a blank cell (−1) is
## the facility's own, and the others a player's treasuries, booked at its
## administrative center (FINANCIAL_MODEL.md, "The accounts").
enum Accounts {
	ACCOUNT_GOVERNMENT,
	ACCOUNT_CORPORATE,
}

## What a [code]line_items.tsv[/code] line item is kept per (its [code]keyed_by[/code] column): a
## blank cell (−1) is kept once, and the others once per facility or player it moves money to or
## from, each a line of its own (see [method Utils.get_line_item_key]; FINANCIAL_MODEL.md, "Line
## items").
enum Counterparties {
	COUNTERPARTY_FACILITY,
	COUNTERPARTY_PLAYER,
}

## A borrower's credit rating, best first: how likely it is to fail what it owes, read by its
## lenders on what it owes over what carries its debt through the cycle, what they remember writing
## off it counted among it. BBB and better is investment grade, and D is default. Debt at a rating
## is lent at the spread that debt at it has gone on to lose (FINANCIAL_MODEL.md, "Risk", a
## borrower's default).
enum CreditRatings {
	RATING_AAA,
	RATING_AA,
	RATING_A,
	RATING_BBB,
	RATING_BB,
	RATING_B,
	RATING_CCC,
	RATING_D,
}

## Random-player selection options for game start.
enum RandomPlayer {
	RANDOM,
}

## Astropolis additions to ivoyager [code]IVBody.BodyFlags[/code]. Bits 40+
## (ivoyager reserves the lower bits).
enum BodyFlags2 {
	BODYFLAGS_STATION = 1 << 40,
	BODYFLAGS_GUI_HAS_MOONS = 1 << 41,
	BODYFLAGS_GUI_HAS_ONE_MOON = 1 << 42, # Earth
	BODYFLAGS_GUI_CLOUDS = 1 << 43, # Gas Giants; for Development "surface" replacement
	BODYFLAGS_GUI_CLOUDS_SURFACE = 1 << 44, # Venus only; for Development "surface" replacement
}
