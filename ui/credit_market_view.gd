# credit_market_view.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name CreditMarketView
extends VBoxContainer

## The Markets tab's Credit view ([ITabMarkets]): the credit market as of its last step, the same
## at every selection (FINANCIAL_MODEL.md, "The credit market"). A line gives its interest rate,
## what its lenders have lent, and what they offer and the builds ask a year at the rate. A table by
## credit rating gives each rating's spread, what the market has lent the borrowers there, what its
## record says debt there went on to lose a year and how far that record weighs in the spread
## (FINANCIAL_MODEL.md, "Risk", a borrower's default). A table of the borrowers, each facility and
## treasury that owes a dollar or more, best rated first and the largest debts first within a
## rating, gives each one's rating, its rating a year before, what it owes and its spread.[br][br]
##
## [method collect] reads the proxies on the proxy thread, and [method update] shows what it read
## on the main thread.

const NO_VALUE := "—" ## Applies, but has no value now.
const RATING_COLUMNS: Array[StringName] = [&"LABEL_RATING", &"LABEL_SPREAD", &"LABEL_LENT",
		&"LABEL_LOST_A_YEAR", &"LABEL_RECORD_WEIGHT"]
const BORROWER_COLUMNS: Array[StringName] = [&"LABEL_BORROWER", &"LABEL_RATING",
		&"LABEL_YEAR_AGO", &"LABEL_OWES", &"LABEL_SPREAD"]

var column_width := 64.0 ## Min width of each value column.

var _usd_inv: float = 1.0 / IVUnits.unit_multipliers[&"$"]
var _summary_label := Label.new()
var _ratings_grid := GridContainer.new()
var _borrowers_grid := GridContainer.new()
var _no_borrowers_label := Label.new()


## Returns the credit market and its borrowers as [method update] takes them: [summary, ratings,
## borrowers], its summary [interest rate, lent, loan supply, loan demand], each rating [rating,
## spread, lent, lost a year, record weight] and each borrower [name, rating, rating a year
## before, owes, spread], a treasury's name its player's and its account's translation key. Proxy
## thread only.
static func collect() -> Array:
	const READING_DEBT := FacilityProxy.CreditReadings.READING_DEBT
	const READING_RATING := FacilityProxy.CreditReadings.READING_RATING
	const READING_RATING_YEAR_AGO := FacilityProxy.CreditReadings.READING_RATING_YEAR_AGO
	const READING_SPREAD := FacilityProxy.CreditReadings.READING_SPREAD
	var dollar: float = IVUnits.unit_multipliers[&"$"]
	var proxy_bus := Proxy.proxy_bus
	var market := proxy_bus.credit_market
	var summary := [market.interest_rate, market.lent, market.loan_supply, market.loan_demand]
	var ratings := []
	var n_ratings := mini(market.rating_spreads.size(), market.rating_debts.size())
	for rating in n_ratings:
		ratings.append([rating, market.rating_spreads[rating], market.rating_debts[rating],
				market.rating_losses[rating], market.rating_weights[rating]])
	var borrowers := []
	for facility in proxy_bus.facility_proxies:
		if !facility:
			continue
		var rating := facility.get_credit_reading(READING_RATING)
		var debt := facility.get_credit_reading(READING_DEBT)
		if is_nan(rating) or !(debt >= dollar):
			continue
		borrowers.append([facility.gui_name, rating,
				facility.get_credit_reading(READING_RATING_YEAR_AGO), debt,
				facility.get_credit_reading(READING_SPREAD)])
	for player in proxy_bus.player_proxies:
		for account in Enums.Accounts.size():
			var rating := player.get_treasury_credit_reading(account, READING_RATING)
			var debt := player.get_treasury_credit_reading(account, READING_DEBT)
			if is_nan(rating) or !(debt >= dollar):
				continue
			borrowers.append([[player.gui_name, Enums.Accounts.keys()[account]], rating,
					player.get_treasury_credit_reading(account, READING_RATING_YEAR_AGO), debt,
					player.get_treasury_credit_reading(account, READING_SPREAD)])
	borrowers.sort_custom(_is_borrower_before)
	return [summary, ratings, borrowers]


# Best rated first, and within a rating the largest debt first.
static func _is_borrower_before(a: Array, b: Array) -> bool:
	var a_rating: float = a[1]
	var b_rating: float = b[1]
	if a_rating != b_rating:
		return a_rating < b_rating
	var a_debt: float = a[3]
	var b_debt: float = b[3]
	return a_debt > b_debt


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_summary_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(content)
	_ratings_grid.columns = RATING_COLUMNS.size()
	content.add_child(_ratings_grid)
	content.add_child(HSeparator.new())
	_borrowers_grid.columns = BORROWER_COLUMNS.size()
	content.add_child(_borrowers_grid)
	_no_borrowers_label.text = &"LABEL_NO_BORROWERS"
	_no_borrowers_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_no_borrowers_label)


## Shows [param data], as [method collect] returns it. Main thread only.
func update(data: Array) -> void:
	var summary: Array = data[0]
	var ratings: Array = data[1]
	var borrowers: Array = data[2]
	var interest_rate: float = summary[0]
	var lent: float = summary[1]
	var offered: float = summary[2]
	var asked: float = summary[3]
	_summary_label.text = "%s: %s    %s: %s    %s: %s    %s: %s" % [
			tr(&"LABEL_INTEREST_RATE"), _format_percent(interest_rate),
			tr(&"LABEL_LENT"), _format_money(lent),
			tr(&"LABEL_OFFERED_A_YEAR"), _format_money(offered),
			tr(&"LABEL_ASKED_A_YEAR"), _format_money(asked)]

	var rating_rows: Array[PackedStringArray] = []
	var rating_tooltips: Array[String] = []
	for row: Array in ratings:
		var rating: int = row[0]
		var spread: float = row[1]
		var rating_lent: float = row[2]
		var lost: float = row[3]
		var weight: float = row[4]
		rating_rows.append(PackedStringArray([_get_rating_name(rating), _format_percent(spread),
				_format_money(rating_lent), _format_percent(lost),
				IVQFormat.number(weight * 100.0, 2) + "%"]))
		var hint := &"HINT_RATING_SPECULATIVE_GRADE"
		if rating <= Enums.CreditRatings.RATING_BBB:
			hint = &"HINT_RATING_INVESTMENT_GRADE"
		elif rating == Enums.CreditRatings.RATING_D:
			hint = &"HINT_RATING_DEFAULT"
		rating_tooltips.append(tr(hint))
	_fill_grid(_ratings_grid, RATING_COLUMNS, rating_rows, rating_tooltips)

	var borrower_rows: Array[PackedStringArray] = []
	for row: Array in borrowers:
		var name_text := ""
		if row[0] is String:
			name_text = row[0]
		else:
			var pair: Array = row[0]
			var account_key: String = pair[1]
			var player_name: String = pair[0]
			name_text = "%s: %s" % [player_name, tr(account_key)]
		var rating: float = row[1]
		var year_ago: float = row[2]
		var debt: float = row[3]
		var spread: float = row[4]
		borrower_rows.append(PackedStringArray([name_text, _get_rating_name(rating),
				_get_rating_name(year_ago), _format_money(debt), _format_percent(spread)]))
	_fill_grid(_borrowers_grid, BORROWER_COLUMNS, borrower_rows, [])
	_no_borrowers_label.visible = borrower_rows.is_empty()


# Fills [param grid] with a header row of [param headers] and [param rows] under it, each row's
# first cell's tooltip in [param tooltips] where it has one, reusing its labels and hiding those
# left over.
func _fill_grid(grid: GridContainer, headers: Array[StringName], rows: Array[PackedStringArray],
		tooltips: Array[String]) -> void:
	var n_columns := headers.size()
	var n_cells := n_columns * (rows.size() + 1)
	while grid.get_child_count() < n_cells:
		var label := Label.new()
		var column := grid.get_child_count() % n_columns
		label.custom_minimum_size.x = column_width
		label.horizontal_alignment = (HORIZONTAL_ALIGNMENT_LEFT if column == 0
				else HORIZONTAL_ALIGNMENT_CENTER)
		label.size_flags_horizontal = SIZE_EXPAND_FILL if column == 0 else SIZE_FILL
		label.mouse_filter = MOUSE_FILTER_PASS
		grid.add_child(label)
	for i in grid.get_child_count():
		var label: Label = grid.get_child(i)
		label.visible = i < n_cells
		if i >= n_cells:
			continue
		@warning_ignore("integer_division")
		var row := i / n_columns - 1
		var column := i % n_columns
		label.text = String(headers[column]) if row < 0 else rows[row][column]
		label.tooltip_text = (tooltips[row] if row >= 0 and column == 0 and row < tooltips.size()
				else "")


func _get_rating_name(rating: float) -> String:
	if !is_finite(rating):
		return NO_VALUE
	var key: String = Enums.CreditRatings.keys()[int(rating)]
	return tr(key)


func _format_percent(share: float) -> String:
	if is_nan(share):
		return NO_VALUE
	var percent := share * 100.0
	if absf(percent) < 0.0005:
		return "0%"
	return IVQFormat.number(percent, 3) + "%"


func _format_money(value: float) -> String:
	if is_nan(value):
		return NO_VALUE
	return IVQFormat.metric_number(value * _usd_inv)
