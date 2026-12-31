# credit_market.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name CreditMarket
extends RefCounted

## The credit market as of its last step (FINANCIAL_MODEL.md, "The credit market"): the one
## interest rate every debt pays, what is lent and asked at it, and its record by credit rating,
## from which each borrower's spread is priced (FINANCIAL_MODEL.md, "Risk", a borrower's
## default). Read it on [member ProxyBus.credit_market]; each borrower's own rating is on its
## proxy ([enum FacilityProxy.CreditReadings], [method PlayerProxy.get_treasury_credit_reading]).
## Money is in the sim's units.[br][br]
##
## WARNING: Lives on the proxy thread. Its containers are not threadsafe.

var interest_rate := NAN ## A rate a year, before a debt's spread; NAN before the first step.
var lent := 0.0 ## What its lenders have lent it, its loans and what it holds.
var loan_supply := 0.0 ## What its lenders offer at the interest rate, a year.
var loan_demand := 0.0 ## What the builds ask past their budgets at the interest rate, a year.
var credit_ration := 1.0 ## The share of what the builds ask that it lends.
## The spread over the interest rate, a year, that debt at each rating pays, by
## [enum Enums.CreditRatings]: what its record says debt there goes on to lose, as far as the
## record weighs ([member rating_weights]), and what the market expected of it for the rest.
var rating_spreads := PackedFloat64Array()
## What the market has lent the borrowers at each rating, by [enum Enums.CreditRatings], as their
## last settlements left them.
var rating_debts := PackedFloat64Array()
## What debt at each rating went on to lose a year on the market's record, by
## [enum Enums.CreditRatings]; NAN where it remembers lending nothing there.
var rating_losses := PackedFloat64Array()
## How far the market's record at each rating weighs in its spread against what it expected of
## debt there, from nothing to all, by [enum Enums.CreditRatings].
var rating_weights := PackedFloat64Array()
