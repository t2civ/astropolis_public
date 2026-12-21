# itab_budget.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name ITabBudget
extends MarginContainer

## "Budget" tab subpanel for [InfoPanel]. Shows the selected entity's chart of
## accounts as one subtab per financial statement (income, cash flow, balance), and
## its budgets in the Funding subtab. A selected body shows links to the facilities
## at it instead.
##
## The income statement is a waterfall: revenue and cost-of-goods groups, a
## derived gross-profit line, an operating-expense group, a derived
## operating-income line, a tax group, and a derived net-income line; each
## group expands to its leaves. The cash-flow statement shows inflow and
## outflow groups (by per-leaf direction) plus a derived net-cash-flow line.
## The balance statement shows asset, liability, and equity groups. Each statement
## shows the facility's own account above its bottom line; a player's treasuries,
## booked at its administrative center, follow it, each as one group of its own
## (FINANCIAL_MODEL.md, "The accounts"). A line item kept per counterparty, such as a treasury's
## funding by facility, is a row for each counterparty, named by both.
##
## Each statement is a grid of recent quarters, newest at right. A header row
## labels the quarters ("2025Q1", ...) and its leftmost cell names the USD
## display unit; the "<" / ">" buttons shift the visible quarter window. Values
## show with SI prefixes ("55.5k").
##
## The Funding subtab shows budgets, each as a bar graph of its lines (FINANCIAL_MODEL.md,
## "Budgets"): its committed lines as shares of what it has to spend a year, and its discretionary
## lines as shares of what they leave, the rest of its budget last. At an administrative center or
## for a player it shows each of its player's treasuries' budgets, each under its credit rating, its
## spread and the rate the credit market lends to it at, and at a facility its own budget, below its
## owners' lines for it where it isn't its player's center and its credit, what its lenders read of
## it: its rating, spread and rate, what it owes as a share of its debt capacity, and the income
## that carries its debt, now and through the cycle (FINANCIAL_MODEL.md, "Risk"). Each bar is its
## line's share, marked on the same scale where the line drew last quarter and where its current
## trend, this quarter's pace, puts it. The bar's tooltip gives both draws, beside a legend of its
## colors. A line its owner sets, a treasury's funding of a facility, a polity's appropriation of an
## agency and its public provision and a facility's R&D and expansion, shows the share it is set at,
## a facility by its short name; with no share it shows what it funds: an appropriation all its
## agency lacks, unbounded across the bar's width, and a funding line nothing. An agency's budgets,
## its treasury's and its facilities', have no rest: what it is appropriated is spent.[br][br]
##
## Where this machine's human plays the player ([method PlayerProxy.is_local_human]), each line its
## owner sets has an Auto checkbox, checked while the player's AI sets it; unchecked, the line is
## held and its bar drags. What it moves is taken up by the budget's lines on auto and its rest, as
## far as they go, or where it has neither, by its other lines. With unlimited money
## ([code]ThreadsafeGlobal.sandbox_unlimited_money[/code]) each of its treasuries' budgets has one
## too, and unchecked its total is typed in. The Balance subtab shows such a treasury's cash as
## unbounded.
##
## The Funding subtab comes first, then placeholder grants and R&D subtabs, then the
## statements' subtabs in [code]Enums.StatementTypes[/code] order.

const SCENE := "res://public/ui/itab_budget.tscn"  ## Scene file for instancing.

const SUBGROUP_INDENT := 25

# Subtotal indices into the proxy's dense subtotals array; MUST match the
# SUBTOTAL_* order in the financials components (server/proxy).
const SUBTOTAL_REVENUE := 0
const SUBTOTAL_COST_OF_GOODS := 1
const SUBTOTAL_OPERATING_EXPENSE := 8
const SUBTOTAL_TAX := 10

const NO_VALUE := "—" ## Applies, but has no value now.
const UNBOUNDED := "∞" ## A line that funds all its counterparty lacks, or unlimited money.
const NO_DRAWS: PackedFloat64Array = [NAN, NAN] # a line's draws where the ledger has none

const FUNDING_TAB := 0

# What a Funding subtab control sets, its first element; see _collect_funding.
enum Controls {
	CONTROL_BUDGET_SHARE, # a treasury's funding of a facility
	CONTROL_BUDGET_TARGET, # what a treasury spends a year
	CONTROL_EXPANSION, # a facility's expansion share
	CONTROL_RESEARCH, # a facility's research share
}

# Placeholder subtabs after the Funding subtab: [tab title, text].
const PLACEHOLDER_TABS := [
	["Grants", """WIP

You can assist and (to some degree) influence the
R & D of your home nation here. (Mainly for agencies.)"""],
	["R&D", """WIP

Set R & D priorities for your own facilities here:
shares of research across knowledge domains, their
research areas and their technologies."""],
]

const PERSIST_MODE := IVGlobal.PERSIST_PROCEDURAL  ## Save/load mode (procedural node).
## Member names persisted by save/load.
const PERSIST_PROPERTIES: Array[StringName] = [
	&"current_tab",
	&"_on_ready_tab",
]

# persisted
var current_tab := 0
var _on_ready_tab := 0

# not persisted
var label_width := 110.0  ## Min width of the leftmost name/label region.
var column_width := 58.0  ## Min width of each quarter column.
var n_visible_quarters := 6  ## Number of quarter columns shown at once.
var arrow_width := 24.0  ## Min width of the "<" / ">" shift buttons and matching row gutters.
var foldable_indent := 20.0  ## Foldable title left-lead (fold-icon + style-box margin); aligns the header's unit label with group titles.
var scroll_correction := 7.0  ## Trailing spacer on the out-of-scroll header; offsets its columns to match the in-scroll content past the vertical scrollbar.
var bar_width := 120.0  ## Min width of the Funding subtab's bars.
var auto_width := 40.0  ## Min width of the Funding subtab's Auto column.

# table indexing
var _db_tables := IVTableData.db_tables
var _n_line_items: int = IVTableData.table_n_rows[&"line_items"]
var _item_names: Array[StringName] = _db_tables[&"line_items"][&"name"]
var _item_statements: PackedInt64Array = _db_tables[&"line_items"][&"statement"]
var _statement_keys := Enums.StatementTypes.keys()
var _account_keys := Enums.Accounts.keys()
var _income_statement := Enums.StatementTypes.STATEMENT_INCOME
var _cash_flow_statement := Enums.StatementTypes.STATEMENT_CASH_FLOW
var _balance_statement := Enums.StatementTypes.STATEMENT_BALANCE
var _first_statement_tab := 1 + PLACEHOLDER_TABS.size()
var _usd_inv: float = 1.0 / IVUnits.unit_multipliers[&"$"]

# line_items entity-name keys for leaf rows, rendered via Label auto-translation
# (entities.csv). _item_subtotals maps each income leaf to its base subtotal index
# (SUBTOTAL_REVENUE, SUBTOTAL_COST_OF_GOODS, SUBTOTAL_OPERATING_EXPENSE, or
# SUBTOTAL_TAX); _item_balance_classes maps each balance leaf to its
# Enums.BalanceClasses; _item_accounts maps each leaf to its Enums.Accounts, -1 for the
# facility's own; _item_keyed_bys maps each to its Enums.Counterparties, -1 for one kept once;
# _item_returns maps each that books a budget line's use to the one that books what came back of
# it, -1 for none. All cached so proxy-thread reads stay safe.
var _item_keys: Array[String] = []
var _item_subtotals := PackedInt32Array()
var _item_balance_classes := PackedInt32Array()
var _item_accounts := PackedInt32Array()
var _item_keyed_bys := PackedInt32Array()
var _item_returns := PackedInt32Array()
var _committed_items := PackedInt32Array() # a treasury's committed lines
var _funding_items := PackedInt32Array() # a treasury's funding of a facility, by Enums.Accounts
var _item_transfers_paid := -1
var _item_reverse_tax_paid := -1
var _item_dividends_paid := -1
var _item_appropriations_paid := -1
var _item_public_provision_paid := -1
var _item_public_research_paid := -1
var _item_funding_received := -1
var _item_loan_proceeds := -1
var _item_payouts_paid := -1
var _item_interest_expense := -1
var _item_income_tax := -1
var _item_research_development := -1
var _item_fixed_assets := -1
var _upkeep_items := PackedInt32Array() # a facility's module maintenance, administration, staffing
var _treasury_cash_items := PackedInt32Array() # each treasury's balance, by Enums.Accounts
var _research_resources := PackedInt32Array() # those tagged research

var _selection_manager: AstroSelectionManager
var _suppress_tab_listener := true

# Last data pushed to the main thread, retained so window shifts re-render
# without another proxy-thread round trip. Series are per-quarter, oldest first,
# with the current (incomplete) quarter last.
var _display_name := &""
var _display_statement := -1
var _display_ordinal_qtr := -1
var _display_groups: Array = []  # [[title, subtotal_series, [[leaf_key, leaf_series], ...]], ...]
var _display_footer: Array = []  # [name, series] or []
var _display_account_groups: Array = []  # a treasury's leaves per group, as _display_groups
var _window_offset := 0  # quarters scrolled back from newest; 0 shows the current quarter

# Blank icon used as the fold-arrow override for a group with no leaves; keeps
# the title's left lead while hiding the (non-functional) arrow.
var _fold_icon_substitute := MeshTexture.new()

# built in code (see _build_ui)
var _tab_container: TabContainer
var _no_budget_label: Label
var _local_selections: LocalSelections
var _content_vboxes: Array[VBoxContainer] = []
var _account_vboxes: Array[VBoxContainer] = []
var _scrolls: Array[ScrollContainer] = []
var _headers: Array[BudgetHeaderRow] = []
var _footers: Array[BudgetGroup] = []  # net-income / net-cash-flow line, a leafless foldable
var _empty_labels: Array[Label] = []
var _funding_header: FundingHeaderRow
var _funding_scroll: ScrollContainer
var _funding_rows: VBoxContainer
var _funding_empty_label: Label

@warning_ignore("unsafe_property_access")
@onready var _memory: Dictionary = get_parent().memory # group open states


func _ready() -> void:
	_precompute_display_names()
	IVStateManager.about_to_free_procedural_nodes.connect(_clear_procedural)
	visibility_changed.connect(_update_tab)
	_selection_manager = IVSelectionManager.get_selection_manager(self)
	_selection_manager.selection_changed.connect(_update_tab)
	_fold_icon_substitute.image_size.x = 16  # match the fold-arrow width
	_build_ui()
	_tab_container.set_current_tab(_on_ready_tab)
	_suppress_tab_listener = false
	_update_tab()


func _clear_procedural() -> void:
	if _selection_manager:
		_selection_manager.selection_changed.disconnect(_update_tab)
		_selection_manager = null
	visibility_changed.disconnect(_update_tab)
	_tab_container.tab_changed.disconnect(_select_tab)


## Refreshes the active budget subtab. Wired to [InfoTabContainer]'s shared 1 s timer.
func timer_update() -> void:
	_update_tab()


func _precompute_display_names() -> void:
	var item_revenue: PackedByteArray = _db_tables[&"line_items"][&"revenue"]
	var item_operating_expense: PackedByteArray = _db_tables[&"line_items"][&"operating_expense"]
	var item_is_tax: PackedByteArray = _db_tables[&"line_items"][&"tax"]
	var item_balance_classes: PackedInt64Array = _db_tables[&"line_items"][&"balance_class"]
	_item_keys.resize(_n_line_items)
	_item_subtotals.resize(_n_line_items)
	_item_balance_classes.resize(_n_line_items)
	var item_accounts: PackedInt64Array = _db_tables[&"line_items"][&"account"]
	_item_accounts = PackedInt32Array(Array(item_accounts))
	var item_keyed_bys: PackedInt64Array = _db_tables[&"line_items"][&"keyed_by"]
	_item_keyed_bys = PackedInt32Array(Array(item_keyed_bys))
	for item in _n_line_items:
		_item_keys[item] = String(_item_names[item])
		if item_is_tax[item]:
			_item_subtotals[item] = SUBTOTAL_TAX
		elif item_operating_expense[item]:
			_item_subtotals[item] = SUBTOTAL_OPERATING_EXPENSE
		else:
			_item_subtotals[item] = SUBTOTAL_REVENUE if item_revenue[item] else SUBTOTAL_COST_OF_GOODS
		_item_balance_classes[item] = item_balance_classes[item]
	_item_returns.resize(_n_line_items)
	_item_returns.fill(-1)
	var funding_paid := _find_item(Enums.UniqueLineItems.GOVERNMENT_FUNDING_PAID)
	var corporate_funding_paid := _find_item(Enums.UniqueLineItems.CORPORATE_FUNDING_PAID)
	_item_appropriations_paid = _find_item(Enums.UniqueLineItems.APPROPRIATIONS_PAID)
	_item_public_provision_paid = _find_item(Enums.UniqueLineItems.PUBLIC_PROVISION_PAID)
	_item_public_research_paid = _find_item(Enums.UniqueLineItems.PUBLIC_RESEARCH_PAID)
	_item_returns[funding_paid] = _find_item(Enums.UniqueLineItems.GOVERNMENT_PAYOUTS_RECEIVED)
	_item_returns[corporate_funding_paid] = _find_item(
			Enums.UniqueLineItems.CORPORATE_PAYOUTS_RECEIVED)
	_funding_items = PackedInt32Array([funding_paid, corporate_funding_paid])
	_committed_items = PackedInt32Array([
		_find_item(Enums.UniqueLineItems.GOVERNMENT_INTEREST_PAID),
		_find_item(Enums.UniqueLineItems.CORPORATE_INTEREST_PAID),
	])
	_item_transfers_paid = _find_item(Enums.UniqueLineItems.TRANSFERS_PAID)
	_item_reverse_tax_paid = _find_item(Enums.UniqueLineItems.REVERSE_TAX_PAID)
	_item_dividends_paid = _find_item(Enums.UniqueLineItems.DIVIDENDS_PAID)
	_item_funding_received = _find_item(Enums.UniqueLineItems.FUNDING_RECEIVED)
	_item_loan_proceeds = _find_item(Enums.UniqueLineItems.LOAN_PROCEEDS)
	_item_payouts_paid = _find_item(Enums.UniqueLineItems.PAYOUTS_PAID)
	_item_interest_expense = _find_item(Enums.UniqueLineItems.INTEREST_EXPENSE)
	_item_income_tax = _find_item(Enums.UniqueLineItems.INCOME_TAX)
	_item_research_development = _find_item(Enums.UniqueLineItems.RESEARCH_DEVELOPMENT)
	_item_fixed_assets = _find_item(Enums.UniqueLineItems.FIXED_ASSETS)
	_upkeep_items = PackedInt32Array([
		_find_item(Enums.UniqueLineItems.MODULE_MAINTENANCE),
		_find_item(Enums.UniqueLineItems.ADMINISTRATION),
		_find_item(Enums.UniqueLineItems.STAFFING),
	])
	_treasury_cash_items = PackedInt32Array([
		_find_item(Enums.UniqueLineItems.GOVERNMENT_CASH),
		_find_item(Enums.UniqueLineItems.CORPORATE_CASH),
	])
	var researches: PackedByteArray = _db_tables[&"resources"][&"research"]
	for resource_type in researches.size():
		if researches[resource_type]:
			_research_resources.append(resource_type)


func _find_item(unique_type: int) -> int:
	return IVTableData.db_find(&"line_items", &"unique_type", unique_type)


func _build_ui() -> void:
	_tab_container = TabContainer.new()
	_tab_container.size_flags_horizontal = SIZE_EXPAND_FILL
	_tab_container.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_tab_container)

	_no_budget_label = Label.new()
	_no_budget_label.text = "No budget data for this selection."
	_no_budget_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_no_budget_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_no_budget_label.hide()
	add_child(_no_budget_label)

	var local_selections_scene: PackedScene = load(LocalSelections.SCENE)
	_local_selections = local_selections_scene.instantiate()
	_local_selections.local_only = true
	_local_selections.header_text = "LABEL_FACILITIES_AT_BODY"
	_local_selections.centered = true
	_local_selections.hide()
	add_child(_local_selections)

	var funding_tab := VBoxContainer.new()
	funding_tab.name = "TAB_FUNDING"  # node name auto-translates as tab title (gui.csv)
	_tab_container.add_child(funding_tab)
	_funding_header = FundingHeaderRow.new(column_width, bar_width, auto_width,
			scroll_correction)
	_funding_header.hide()
	funding_tab.add_child(_funding_header)
	_funding_scroll = ScrollContainer.new()
	_funding_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_funding_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_funding_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	funding_tab.add_child(_funding_scroll)
	_funding_rows = VBoxContainer.new()
	_funding_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_funding_scroll.add_child(_funding_rows)
	_funding_empty_label = Label.new()
	_funding_empty_label.text = "No funding lines for this selection."
	_funding_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_funding_empty_label.hide()
	funding_tab.add_child(_funding_empty_label)

	for placeholder: Array in PLACEHOLDER_TABS:
		var placeholder_label := Label.new()
		placeholder_label.name = placeholder[0]
		placeholder_label.text = placeholder[1]
		placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		placeholder_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_tab_container.add_child(placeholder_label)

	var n_statements := _statement_keys.size()
	_content_vboxes.resize(n_statements)
	_account_vboxes.resize(n_statements)
	_scrolls.resize(n_statements)
	_headers.resize(n_statements)
	_footers.resize(n_statements)
	_empty_labels.resize(n_statements)
	for statement in n_statements:
		var tab := VBoxContainer.new()
		var statement_key: String = _statement_keys[statement]
		tab.name = statement_key  # node name auto-translates as tab title (entities.csv)
		_tab_container.add_child(tab)

		var header := BudgetHeaderRow.new(label_width, column_width, arrow_width,
				foldable_indent, scroll_correction, n_visible_quarters)
		header.shift_requested.connect(_shift_window)
		header.hide()
		tab.add_child(header)

		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tab.add_child(scroll)
		var content := VBoxContainer.new()
		content.size_flags_horizontal = SIZE_EXPAND_FILL
		content.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.add_child(content)

		# Groups and the bottom-line footer live inside the scroll — the whole
		# statement is one scrollable unit; only the header stays pinned outside.
		# The footer is itself a leafless foldable so it shares the groups' styling.
		var groups_vbox := VBoxContainer.new()
		groups_vbox.size_flags_horizontal = SIZE_EXPAND_FILL
		content.add_child(groups_vbox)

		var footer := BudgetGroup.new(_memory, label_width, column_width, arrow_width,
				n_visible_quarters, _fold_icon_substitute)
		footer.hide()
		content.add_child(footer)

		var accounts_vbox := VBoxContainer.new()
		accounts_vbox.size_flags_horizontal = SIZE_EXPAND_FILL
		content.add_child(accounts_vbox)

		var empty_label := Label.new()
		empty_label.text = "No line items."
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.hide()
		tab.add_child(empty_label)

		_content_vboxes[statement] = groups_vbox
		_account_vboxes[statement] = accounts_vbox
		_scrolls[statement] = scroll
		_headers[statement] = header
		_footers[statement] = footer
		_empty_labels[statement] = empty_label

	_tab_container.tab_changed.connect(_select_tab)


func _select_tab(tab: int) -> void:
	if !_suppress_tab_listener:
		_on_ready_tab = tab
	current_tab = tab
	_update_tab()


func _update_tab(_dummy := false) -> void:
	if !visible or !IVStateManager.is_threads_allowed():
		return
	var selection := _selection_manager.get_selection()
	var target_name := _selection_manager.get_name()
	if selection is IVBody or selection is LocusProxy:
		_show_only(_local_selections)
	elif MainThreadGlobal.has_development(target_name):
		MainThreadGlobal.call_proxy_thread(_get_proxy_data.bind(target_name))
	else:
		_update_no_budget()


func _update_no_budget() -> void:
	_show_only(_no_budget_label)


func _show_only(view: Control) -> void:
	for control: Control in [_tab_container, _no_budget_label, _local_selections]:
		control.visible = control == view


# ******************************* PROXY THREAD ********************************

func _get_proxy_data(target_name: StringName) -> void:
	var proxy := Proxy.get_proxy_by_name(target_name)
	if !proxy or !proxy.has_financials():
		_update_no_budget.call_deferred()
		return

	var tab := current_tab
	if tab == FUNDING_TAB:
		_update_funding_display.call_deferred(_collect_funding(proxy))
		return
	if tab < _first_statement_tab:
		_show_placeholder.call_deferred()
		return
	var statement := tab - _first_statement_tab
	var ordinal_qtr := proxy.ordinal_qtr
	var groups := []
	var footer := []
	var accountings := proxy.get_financials_accountings().duplicate()

	if statement == _income_statement:
		# Income waterfall: gross profit and operating income render as leafless
		# subtotal lines; the opex group (a gain subtracting) and the tax group (signed
		# like SUBTOTAL_TAX) sit above and below operating income, and net income is the
		# bottom-line footer. The opex and tax groups are summed from their leaves (no
		# tracked-subtotal history getter).
		var subtotals := proxy.get_financials_subtotals()
		var revenue_history := proxy.get_financials_revenue_history()
		var cogs_history := proxy.get_financials_cost_of_goods_sold_history()
		groups.append(_collect_group(proxy, accountings, SUBTOTAL_REVENUE,
				"SUBTOTAL_REVENUE", subtotals[SUBTOTAL_REVENUE], revenue_history))
		groups.append(_collect_group(proxy, accountings, SUBTOTAL_COST_OF_GOODS,
				"SUBTOTAL_COST_OF_GOODS", subtotals[SUBTOTAL_COST_OF_GOODS], cogs_history))
		var revenue_series := _make_series(revenue_history, subtotals[SUBTOTAL_REVENUE])
		var cogs_series := _make_series(cogs_history, subtotals[SUBTOTAL_COST_OF_GOODS])
		var gross_profit_series := _subtract_series(revenue_series, cogs_series)
		groups.append(["SUBTOTAL_GROSS_PROFIT", gross_profit_series, []])
		var opex_group := _collect_signed_group(proxy, accountings, SUBTOTAL_OPERATING_EXPENSE,
				"SUBTOTAL_OPERATING_EXPENSE", false)
		groups.append(opex_group)
		var opex_series: PackedFloat64Array = opex_group[1]
		var operating_income_series := _subtract_series(gross_profit_series, opex_series)
		groups.append(["SUBTOTAL_OPERATING_INCOME", operating_income_series, []])
		var tax_group := _collect_signed_group(proxy, accountings, SUBTOTAL_TAX, "SUBTOTAL_TAX",
				true)
		groups.append(tax_group)
		var tax_series: PackedFloat64Array = tax_group[1]
		var net_income_series := operating_income_series.duplicate()
		_add_series(net_income_series, tax_series)
		footer = ["SUBTOTAL_NET_INCOME", net_income_series]
	elif statement == _cash_flow_statement:
		# Inflow/outflow group series are summed from their leaf series (cash-flow
		# direction is per-leaf; only the net is a tracked subtotal).
		var inflow_group := _collect_summed_group(proxy, accountings, _cash_flow_statement,
				_item_subtotals, SUBTOTAL_REVENUE, "CASH_INFLOWS")
		var outflow_group := _collect_summed_group(proxy, accountings, _cash_flow_statement,
				_item_subtotals, SUBTOTAL_COST_OF_GOODS, "CASH_OUTFLOWS")
		groups.append(inflow_group)
		groups.append(outflow_group)
		var inflow_series: PackedFloat64Array = inflow_group[1]
		var outflow_series: PackedFloat64Array = outflow_group[1]
		footer = ["SUBTOTAL_NET_CASH_FLOW", _subtract_series(inflow_series, outflow_series)]
	elif statement == _balance_statement:
		# Asset / liability / equity groups (by per-leaf balance_class); a group with
		# no nonzero leaf is dropped so unused sections stay hidden. No footer (the
		# balancing identity is a later step).
		_append_balance_group(groups, proxy, accountings,
				Enums.BalanceClasses.BALANCE_CLASS_ASSET, "SUBTOTAL_ASSETS")
		_append_balance_group(groups, proxy, accountings,
				Enums.BalanceClasses.BALANCE_CLASS_LIABILITY, "SUBTOTAL_LIABILITIES")
		_append_balance_group(groups, proxy, accountings,
				Enums.BalanceClasses.BALANCE_CLASS_EQUITY, "SUBTOTAL_EQUITY")

	var account_groups := _collect_account_groups(proxy, accountings, statement)
	_update_tab_display.call_deferred(target_name, statement, ordinal_qtr, groups, footer,
			account_groups)


func _collect_group(proxy: Proxy, accountings: Dictionary[int, float], subtotal: int, title: String,
		subtotal_value: float, subtotal_history: PackedFloat64Array) -> Array:
	# Leaves in table order, matching this group, with any nonzero quarter (the
	# current value drops to 0 right after rollover, so history must count too).
	var rows := []
	for item in _n_line_items:
		if _item_statements[item] != _income_statement or _item_accounts[item] != -1:
			continue
		if _item_subtotals[item] != subtotal:
			continue
		for leaf: Array in _get_leaves(proxy, accountings, item):
			var leaf_series: PackedFloat64Array = leaf[1]
			if _has_nonzero(leaf_series):
				rows.append(leaf)
	return [title, _make_series(subtotal_history, subtotal_value), rows]


func _collect_summed_group(proxy: Proxy, accountings: Dictionary[int, float], statement: int,
		classifier: PackedInt32Array, class_value: int, title: String) -> Array:
	# Like _collect_group, but the group series is summed from its leaf series
	# rather than read from a tracked subtotal. Used for cash-flow direction groups
	# (classifier _item_subtotals, where only the net is a tracked subtotal) and balance-sheet
	# groups (classifier _item_balance_classes). Leaves in table order, matching this
	# statement and classifier value, with any nonzero quarter.
	var rows := []
	var group_series := PackedFloat64Array()
	for item in _n_line_items:
		if _item_statements[item] != statement or _item_accounts[item] != -1:
			continue
		if classifier[item] != class_value:
			continue
		for leaf: Array in _get_leaves(proxy, accountings, item):
			var leaf_series: PackedFloat64Array = leaf[1]
			_add_series(group_series, leaf_series)
			if _has_nonzero(leaf_series):
				rows.append(leaf)
	return [title, group_series, rows]


func _collect_signed_group(proxy: Proxy, accountings: Dictionary[int, float], subtotal: int,
		title: String, revenue_adds: bool) -> Array:
	# Like _collect_summed_group over the income leaves of one subtotal, but signs each
	# leaf into the group the way the subtotal does: a revenue leaf adds where
	# revenue_adds and a cost subtracts (the tax group, TAX_REVENUE less
	# INCOME_TAX, the net tax effect on net income), or the reverse (the opex group, its
	# costs less its gains). Each displayed leaf keeps its raw magnitude.
	var item_revenue: PackedByteArray = _db_tables[&"line_items"][&"revenue"]
	var rows := []
	var group_series := PackedFloat64Array()
	for item in _n_line_items:
		if (_item_statements[item] != _income_statement or _item_accounts[item] != -1
				or _item_subtotals[item] != subtotal):
			continue
		for leaf: Array in _get_leaves(proxy, accountings, item):
			var leaf_series: PackedFloat64Array = leaf[1]
			if bool(item_revenue[item]) == revenue_adds:
				_add_series(group_series, leaf_series)
			else:
				_subtract_into_series(group_series, leaf_series)
			if _has_nonzero(leaf_series):
				rows.append(leaf)
	return [title, group_series, rows]


func _append_balance_group(groups: Array, proxy: Proxy, accountings: Dictionary[int, float],
		balance_class: int, title: String) -> void:
	# Appends the balance-class group unless it has no nonzero leaf (keeps empty
	# Liabilities / Equity sections hidden).
	var group := _collect_summed_group(proxy, accountings, _balance_statement,
			_item_balance_classes, balance_class, title)
	var rows: Array = group[2]
	if !rows.is_empty():
		groups.append(group)


func _collect_account_groups(proxy: Proxy, accountings: Dictionary[int, float],
		statement: int) -> Array:
	# One group per treasury with any nonzero leaf in this statement, its series the net of its
	# leaves: revenue, inflows and assets add, and the rest subtracts.
	# A treasury with unlimited money is never short, so its cash shows as unbounded.
	var item_revenue: PackedByteArray = _db_tables[&"line_items"][&"revenue"]
	var is_unbounded := statement == _balance_statement and _has_unlimited_money(proxy)
	var player := proxy as PlayerProxy
	if proxy is FacilityProxy:
		player = (proxy as FacilityProxy).player
	var groups := []
	for account in _account_keys.size():
		var rows := []
		var group_series := PackedFloat64Array()
		for item in _n_line_items:
			if _item_statements[item] != statement or _item_accounts[item] != account:
				continue
			var adds := (_item_balance_classes[item] == Enums.BalanceClasses.BALANCE_CLASS_ASSET
					if statement == _balance_statement else bool(item_revenue[item]))
			for leaf: Array in _get_leaves(proxy, accountings, item):
				var leaf_series: PackedFloat64Array = leaf[1]
				if is_unbounded and _treasury_cash_items.has(item):
					leaf_series.fill(INF)
					leaf[1] = leaf_series
				if adds:
					_add_series(group_series, leaf_series)
				else:
					_subtract_into_series(group_series, leaf_series)
				if _has_nonzero(leaf_series):
					rows.append(leaf)
		if !rows.is_empty():
			groups.append([_get_account_name(player, account), group_series, rows])
	return groups


func _get_leaves(proxy: Proxy, accountings: Dictionary[int, float], item: int) -> Array:
	# [[name, series], ...] for line item [param item]: one leaf where it is kept once, its name a
	# translation key, and one per counterparty where it is kept per counterparty, its name a pair
	# of the item's key and the counterparty's name, translated on the main thread.
	if _item_keyed_bys[item] == -1:
		var current_value: float = accountings.get(item, 0.0)
		return [[_item_keys[item], _make_series(proxy.get_financials_accounting_history(item),
				current_value)]]
	var leaves := []
	for key in proxy.get_financials_counterparty_keys(item):
		var key_value: float = accountings.get(key, 0.0)
		leaves.append([_get_line_name(item, key),
				_make_series(proxy.get_financials_accounting_history(key), key_value)])
	return leaves


func _add_series(into: PackedFloat64Array, add: PackedFloat64Array) -> void:
	if into.size() < add.size():
		into.resize(add.size())
	for q in add.size():
		into[q] += add[q]


func _subtract_into_series(into: PackedFloat64Array, sub: PackedFloat64Array) -> void:
	if into.size() < sub.size():
		into.resize(sub.size())
	for q in sub.size():
		into[q] -= sub[q]


func _has_nonzero(series: PackedFloat64Array) -> bool:
	for value in series:
		if value != 0.0:
			return true
	return false


func _make_series(history: PackedFloat64Array, current_value: float) -> PackedFloat64Array:
	var series := history.duplicate()
	series.append(current_value)
	return series


func _subtract_series(a: PackedFloat64Array, b: PackedFloat64Array) -> PackedFloat64Array:
	var n := maxi(a.size(), b.size())
	var result := PackedFloat64Array()
	result.resize(n)
	for q in n:
		var av := a[q] if q < a.size() else 0.0
		var bv := b[q] if q < b.size() else 0.0
		result[q] = av - bv
	return result


func _collect_funding(proxy: Proxy) -> Array:
	# [[title, total, committed_rows, discretionary_rows, control, taxes, rating], ...], each row
	# [name, share, line, draws, base, control], its draws what it drew last quarter and this
	# quarter's pace, as rates a year (_get_draws), and its base what its share is of: at an
	# administrative center or for a player, each of the player's treasuries that has a budget or a
	# line; at a facility its own budget, after its owners' lines for it where it isn't its player's
	# center, what its lenders read of it and what its expansion borrows where it borrows. A control
	# is empty where this machine's human can't set the line or budget, and else [Controls, proxy
	# name, index, is held, limit], its index a budget line's key, a treasury's account or the build
	# share's operation, and its limit the most a line's share may be set at or a budget's total
	# now. A polity's government treasury's panel has its taxes, each [tax, rate, threshold], shown
	# under its title, and a borrower's its rating, [rating, spread, rate].
	var player: PlayerProxy
	var facility: FacilityProxy
	if proxy is PlayerProxy:
		player = proxy
	elif proxy is FacilityProxy:
		facility = proxy
		player = facility.player
	if !player:
		return []
	var center := player.administrative_center
	var is_local := player.is_local_human()
	var panels := []
	if center and (!facility or facility == center):
		var keys: Array[int] = []
		keys.assign(player.budget_lines.keys())
		keys.sort_custom(_is_key_before)
		for account in player.budgets.size():
			var panel := _collect_treasury(player, center, account, keys, is_local)
			if !panel.is_empty():
				panels.append(panel)
	if !facility:
		return panels
	if center and facility != center:
		panels.append_array(_collect_owner_lines(facility, player, center, is_local))
	var credit_panel := _collect_credit(facility)
	if !credit_panel.is_empty():
		panels.append(credit_panel)
	var borrowing_panel := _collect_borrowing(facility)
	if !borrowing_panel.is_empty():
		panels.append(borrowing_panel)
	var budget_panel := _collect_facility_budget(facility, is_local)
	if !budget_panel.is_empty():
		panels.append(budget_panel)
	return panels


func _collect_facility_budget(facility: FacilityProxy, is_local: bool) -> Array:
	# The facility's budget, or empty before its first interval: its committed lines, its
	# operations' loss among them where its income is below nothing, and its business research, as
	# shares of what it has to spend, and its R&D and expansion at the shares they are set at of
	# what those leave, its payouts the rest where it isn't an agency's. What its expansion drew is
	# what its fixed assets gained, net of what came down; what its research drew shows on its
	# business research where it has any, the ledger booking both alike. Its R&D and expansion are
	# controls where [param is_local].
	const BUDGET_INCOME := FacilityProxy.BudgetLines.BUDGET_INCOME
	const BUDGET_FUNDING := FacilityProxy.BudgetLines.BUDGET_FUNDING
	const BUDGET_UPKEEP := FacilityProxy.BudgetLines.BUDGET_UPKEEP
	const BUDGET_INTEREST := FacilityProxy.BudgetLines.BUDGET_INTEREST
	const BUDGET_TAX := FacilityProxy.BudgetLines.BUDGET_TAX
	const BUDGET_REPLACEMENT := FacilityProxy.BudgetLines.BUDGET_REPLACEMENT
	const BUDGET_BUSINESS_RESEARCH := FacilityProxy.BudgetLines.BUDGET_BUSINESS_RESEARCH
	const BUDGET_RESEARCH := FacilityProxy.BudgetLines.BUDGET_RESEARCH
	const BUDGET_EXPANSION := FacilityProxy.BudgetLines.BUDGET_EXPANSION
	var lines := facility.budget_lines
	if is_nan(lines[BUDGET_INCOME]):
		return []
	var income := lines[BUDGET_INCOME]
	var total := maxf(income, 0.0) + lines[BUDGET_FUNDING]
	# A unitary facility books only what it buys and sells, never what its upkeep or R&D draws.
	var upkeep_draws := NO_DRAWS
	var research_draws := NO_DRAWS
	if !facility.unitary:
		upkeep_draws = PackedFloat64Array([0.0, 0.0])
		for item in _upkeep_items:
			var item_draws := _get_draws(facility, item, false)
			upkeep_draws[0] += item_draws[0]
			upkeep_draws[1] += item_draws[1]
		research_draws = _get_draws(facility, _item_research_development, false)
	var business_research := lines[BUDGET_BUSINESS_RESEARCH]
	var business_draws := NO_DRAWS
	if business_research > 0.0:
		business_draws = research_draws
		research_draws = NO_DRAWS
	var committed_rows := []
	var committed := 0.0
	for row: Array in [
		["LABEL_UPKEEP", lines[BUDGET_UPKEEP], upkeep_draws],
		[_item_keys[_item_interest_expense], lines[BUDGET_INTEREST],
				_get_draws(facility, _item_interest_expense, false)],
		[_item_keys[_item_income_tax], lines[BUDGET_TAX],
				_get_draws(facility, _item_income_tax, false)],
		["LABEL_REPLACEMENT", lines[BUDGET_REPLACEMENT], NO_DRAWS],
		["LABEL_OPERATIONS_LOSS", maxf(-income, 0.0), NO_DRAWS],
		["LABEL_BUSINESS_RESEARCH", business_research, business_draws],
	]:
		var line: float = row[1]
		if !(line > 0.0):
			continue
		committed += line
		committed_rows.append([row[0], line / total if total > 0.0 else NAN, line, row[2], total,
				[]])
	var left := maxf(total - committed, 0.0)
	var research := lines[BUDGET_RESEARCH]
	var expansion := lines[BUDGET_EXPANSION]
	var research_share := _get_research_share(facility)
	var expansion_share := _get_expansion_share(facility)
	var is_research_held := _is_research_held(facility)
	var is_expansion_held := facility.is_expansion_share_held()
	var has_rest := !_is_agency(facility.player)
	var research_control := []
	var expansion_control := []
	if is_local:
		research_control = [Controls.CONTROL_RESEARCH, facility.name, -1, is_research_held,
				_get_cap(expansion_share if is_expansion_held else 0.0,
				has_rest or !is_expansion_held)]
		expansion_control = [Controls.CONTROL_EXPANSION, facility.name, -1, is_expansion_held,
				_get_cap(research_share if is_research_held else 0.0,
				has_rest or !is_research_held)]
	# NOTE: What its fixed assets gained, net of what came down, stands in for what its expansion
	# drew, past what replaced worn plant at its book value (FINANCIAL_MODEL.md, "Budgets, as
	# built").
	var discretionary_rows := []
	for row: Array in [
		[_item_keys[_item_research_development], research_share, research, research_draws,
				research_control],
		["LABEL_EXPANSION", expansion_share, expansion,
				_get_balance_gains(facility, _item_fixed_assets), expansion_control],
	]:
		discretionary_rows.append([row[0], row[1], row[2], row[3], left, row[4]])
	if !has_rest:
		return [facility.gui_name, total, committed_rows, discretionary_rows, []]
	# Where it houses its residents its income counts their pay, so the rest reaches them as wages
	# as well as payouts, and the ledger doesn't tell which wages its upkeep's staffing took.
	var rest_name: String = _item_keys[_item_payouts_paid]
	var rest_draws := _get_draws(facility, _item_payouts_paid, false)
	if facility.get_population_number() > 0.0:
		rest_name = "LABEL_PAY_AND_PAYOUTS"
		rest_draws = NO_DRAWS
	discretionary_rows.append([rest_name, maxf(1.0 - research_share - expansion_share, 0.0),
			maxf(left - research - expansion, 0.0), rest_draws, left, []])
	return [facility.gui_name, total, committed_rows, discretionary_rows, []]


func _collect_treasury(player: PlayerProxy, center: FacilityProxy, account: int,
		keys: Array[int], is_local: bool) -> Array:
	# A treasury's budget, or empty where it has neither a budget nor a line. Its committed lines'
	# shares are of what it has to spend, and its discretionary lines' of what they leave, its
	# funding lines', appropriations' and provision's those they are set at, or the share of what a
	# line with none funds, which its rest, transfers or dividends, takes last; an agency's has none.
	# Those set at a share are controls where [param is_local], and its budget too with unlimited
	# money.
	var budget := player.budgets[account]
	var committed_rows := []
	var discretionary_rows := []
	var committed := 0.0
	var share_sum := 0.0
	for key in keys:
		var item := Utils.get_line_item_type(key)
		if _item_accounts[item] != account:
			continue
		var line: float = player.budget_lines[key]
		var draws := _get_draws(center, key, true)
		if _committed_items.has(item):
			committed += line
			committed_rows.append([_get_line_name(item, key), NAN, line, draws, NAN, []])
			continue
		# What a line with no share funds differs by line, all its agency lacks for an appropriation
		# and nothing for a funding line, so it shows the line as published.
		var share := INF if is_inf(line) else (line / budget if budget > 0.0 else NAN)
		var control := []
		if _is_share_item(item, account) and is_finite(player.get_budget_share(key)):
			share = player.get_budget_share(key)
			line = share * budget
			if is_local:
				control = [Controls.CONTROL_BUDGET_SHARE, player.name, key,
						player.is_budget_share_held(key), _get_share_cap(player, account, key)]
		if is_finite(share):
			share_sum += share
		discretionary_rows.append([_get_funding_line_name(item, key), share, line, draws, budget,
				control])
	if !(budget > 0.0) and committed_rows.is_empty() and discretionary_rows.is_empty():
		return []
	var total := budget + committed
	for row: Array in committed_rows:
		var line: float = row[2]
		row[1] = line / total if total > 0.0 else NAN
		row[4] = total
	var is_government := account == Enums.Accounts.ACCOUNT_GOVERNMENT
	if _has_rest(player):
		var rest_key := _item_transfers_paid if is_government else _item_dividends_paid
		var rest_share := maxf(1.0 - share_sum, 0.0) if budget > 0.0 else NAN
		if is_government:
			# Its reverse tax is paid out of the rest before the transfers (FINANCIAL_MODEL.md, "A
			# government's taxes and transfers"), so its share is what it drew, at the quarter's
			# pace or else last quarter's.
			var reverse_draws := _get_draws(center, _item_reverse_tax_paid, false)
			var drawn := reverse_draws[1] if is_finite(reverse_draws[1]) else reverse_draws[0]
			if player.get_tax_rate(PlayerProxy.Taxes.TAX_REVERSE) > 0.0 or drawn > 0.0:
				var reverse_share := NAN
				if is_finite(rest_share):
					reverse_share = 0.0
					if is_finite(drawn):
						reverse_share = clampf(drawn / budget, 0.0, rest_share)
					rest_share -= reverse_share
				discretionary_rows.append([_item_keys[_item_reverse_tax_paid], reverse_share,
						reverse_share * budget, reverse_draws, budget, []])
		discretionary_rows.append([_item_keys[rest_key], rest_share, rest_share * budget,
				_get_draws(center, rest_key, false), budget, []])
	var budget_control := []
	if is_local and ThreadsafeGlobal.sandbox_unlimited_money:
		var target := player.get_budget_target(account)
		budget_control = [Controls.CONTROL_BUDGET_TARGET, player.name, account,
				player.is_budget_target_held(account), target if target >= 0.0 else total]
	var taxes := _get_taxes(player) if is_government and player.polity == player else []
	return [_get_account_name(player, account), total, committed_rows, discretionary_rows,
			budget_control, taxes, _get_treasury_rating(player, account)]


func _collect_owner_lines(facility: FacilityProxy, player: PlayerProxy,
		center: FacilityProxy, is_local: bool) -> Array:
	# The lines of [param facility]'s owners' treasuries that fund it, as one panel, each at the
	# share it is set at, or with none at the nothing it funds (_collect_treasury); those set at a
	# share are controls where [param is_local].
	var rows := []
	for account in player.budgets.size():
		var key := Utils.get_line_item_key(_funding_items[account], facility.facility_id)
		var line := player.get_budget_line(key)
		if is_nan(line):
			continue
		var budget := player.budgets[account]
		var share := INF if is_inf(line) else (line / budget if budget > 0.0 else NAN)
		var control := []
		if is_finite(player.get_budget_share(key)):
			share = player.get_budget_share(key)
			line = share * budget
			if is_local:
				control = [Controls.CONTROL_BUDGET_SHARE, player.name, key,
						player.is_budget_share_held(key), _get_share_cap(player, account, key)]
		rows.append([[_get_account_name(player, account), player.gui_name], share, line,
				_get_draws(center, key, true), budget, control])
	if rows.is_empty():
		return []
	return [[_item_keys[_item_funding_received], NAN, [], rows, []]]


func _collect_credit(facility: FacilityProxy) -> Array:
	# What [param facility]'s lenders read of its own account as one panel, or empty before its
	# first interval or where it neither owes nor could: its rating, its spread and the rate its
	# debt pays; what it owes on the scale of its debt capacity, that capacity at its interest
	# cover, and what carries its debt a year, now and through the cycle; and what the credit
	# market remembers writing off it. What it owes and could are sums, not rates a year.
	const READING_DEBT := FacilityProxy.CreditReadings.READING_DEBT
	const READING_CARRIED := FacilityProxy.CreditReadings.READING_CARRIED
	const READING_CARRIED_MEAN := FacilityProxy.CreditReadings.READING_CARRIED_MEAN
	const READING_WRITTEN_OFF := FacilityProxy.CreditReadings.READING_WRITTEN_OFF
	const READING_RATING := FacilityProxy.CreditReadings.READING_RATING
	const READING_SPREAD := FacilityProxy.CreditReadings.READING_SPREAD
	const READING_RATE := FacilityProxy.CreditReadings.READING_RATE
	const READING_DEBT_RATE := FacilityProxy.CreditReadings.READING_DEBT_RATE
	const READING_DEBT_CAPACITY := FacilityProxy.CreditReadings.READING_DEBT_CAPACITY
	var debt := facility.get_credit_reading(READING_DEBT)
	var capacity := facility.get_credit_reading(READING_DEBT_CAPACITY)
	if is_nan(debt) or !(debt > 0.0 or capacity > 0.0):
		return []
	var carried := facility.get_credit_reading(READING_CARRIED)
	var carried_mean := facility.get_credit_reading(READING_CARRIED_MEAN)
	var written_off := facility.get_credit_reading(READING_WRITTEN_OFF)
	var rows := [
		["LABEL_DEBT_OWED", debt / capacity if capacity > 0.0 else NAN, debt, NO_DRAWS, capacity,
				[]],
		[["LABEL_DEBT_CAPACITY_AT_COVER", IVQFormat.number(facility.interest_cover, 2)], NAN,
				capacity, NO_DRAWS, NAN, []],
		["LABEL_DEBT_SERVICE_INCOME", NAN, carried, NO_DRAWS, NAN, []],
		["LABEL_THROUGH_THE_CYCLE", carried_mean / carried if carried > 0.0 else NAN, carried_mean,
				NO_DRAWS, carried, []],
	]
	if written_off > 0.0:
		rows.append(["LABEL_WRITTEN_OFF", NAN, written_off, NO_DRAWS, NAN, []])
	var rating := [facility.get_credit_reading(READING_RATING),
			facility.get_credit_reading(READING_SPREAD), facility.get_credit_reading(READING_RATE),
			facility.get_credit_reading(READING_DEBT_RATE)]
	return ["LABEL_CREDIT", NAN, [], rows, [], [], rating]


func _collect_borrowing(facility: FacilityProxy) -> Array:
	# What [param facility]'s expansion borrows past its line from the credit market as one panel,
	# or empty where it neither borrows nor borrowed last quarter or this one. Borrowing goes to
	# expansion alone, so it isn't among the shares of what the committed lines leave. Its bar is
	# on the scale of the largest of what it borrows and what it drew.
	var line := facility.get_budget_line(FacilityProxy.BudgetLines.BUDGET_BORROWING)
	if is_nan(line):
		return []
	var draws := _get_draws(facility, _item_loan_proceeds, false)
	var base := line
	for drawn in draws:
		if is_finite(drawn):
			base = maxf(base, drawn)
	if !(base > 0.0):
		return []
	return [_item_keys[_item_loan_proceeds], NAN, [],
			[["LABEL_EXPANSION", line / base, line, draws, base, []]], []]


# What the line kept under [param key] at [param center] drew, net of what came back of it where
# [param is_net], as rates a year: last quarter, NAN before a quarter has ended, and this quarter's
# pace, NAN before an interval of it has booked.
func _get_draws(center: FacilityProxy, key: int, is_net: bool) -> PackedFloat64Array:
	var returned_key := -1
	var returned_item := _item_returns[Utils.get_line_item_type(key)]
	if is_net and returned_item != -1:
		returned_key = Utils.get_line_item_key(returned_item, Utils.get_line_item_counterparty(key))
	var draws := NO_DRAWS.duplicate()
	var history := center.get_financials_accounting_history(key)
	if !history.is_empty():
		var drawn := history[-1]
		if returned_key != -1:
			drawn -= center.get_financials_accounting_history(returned_key)[-1]
		draws[0] = (drawn * IVUnits.YEAR
				/ Utils.get_ordinal_quarter_duration(center.ordinal_qtr - 1))
	var elapsed := _get_elapsed(center)
	if elapsed > 0.0:
		var accountings := center.get_financials_accountings()
		var drawn: float = accountings.get(key, 0.0)
		if returned_key != -1:
			drawn -= accountings.get(returned_key, 0.0)
		draws[1] = drawn * IVUnits.YEAR / elapsed
	return draws


# What [param facility]'s balance [param item] gained, as rates a year: last quarter, NAN before
# two quarters have ended, and this quarter's pace, NAN before an interval of it has booked.
func _get_balance_gains(facility: FacilityProxy, item: int) -> PackedFloat64Array:
	var gains := NO_DRAWS.duplicate()
	var history := facility.get_financials_accounting_history(item)
	if history.size() >= 2:
		gains[0] = ((history[-1] - history[-2]) * IVUnits.YEAR
				/ Utils.get_ordinal_quarter_duration(facility.ordinal_qtr - 1))
	var elapsed := _get_elapsed(facility)
	if elapsed > 0.0 and !history.is_empty():
		var balance: float = facility.get_financials_accountings().get(item, 0.0)
		gains[1] = (balance - history[-1]) * IVUnits.YEAR / elapsed
	return gains


# The time from the start of [param facility]'s quarter to the last interval its ledger is booked
# through; nothing or less before one of the quarter's has.
func _get_elapsed(facility: FacilityProxy) -> float:
	return facility.interval_time - Utils.get_time_at_ordinal_quarter(facility.ordinal_qtr)


# What of [param base] [param drawn] is, or NAN where either has no value.
func _get_drawn_share(drawn: float, base: float) -> float:
	if !is_finite(drawn) or !(base > 0.0) or is_inf(base):
		return NAN
	return drawn / base


# The keys of the treasury [param account]'s lines that have a share: its funding lines, and a
# government treasury's appropriations, public provision and public research.
func _get_share_keys(player: PlayerProxy, account: int) -> Array[int]:
	var keys: Array[int] = []
	for key in player.budget_shares:
		if _is_share_item(Utils.get_line_item_type(key), account) and is_finite(
				player.budget_shares[key]):
			keys.append(key)
	return keys


# Whether [param item] is a line of the treasury [param account]'s budget set as a share of it.
func _is_share_item(item: int, account: int) -> bool:
	return (item == _funding_items[account]
			or ((item == _item_appropriations_paid or item == _item_public_provision_paid
			or item == _item_public_research_paid) and _item_accounts[item] == account))


# The most the treasury [param account]'s line kept under [param key] may be set at
# (_get_cap).
func _get_share_cap(player: PlayerProxy, account: int, key: int) -> float:
	var held_sum := 0.0
	var is_any_auto := _has_rest(player)
	for line_key in _get_share_keys(player, account):
		if line_key == key:
			continue
		if player.is_budget_share_held(line_key):
			held_sum += player.budget_shares[line_key]
		else:
			is_any_auto = true
	return _get_cap(held_sum, is_any_auto)


# The most a line of a budget may be set at where the budget's other lines held take
# [param held_sum]: what they leave where [param is_any_auto], a line on auto or the rest taking up
# the move, or all of it, where the other lines are taken up instead.
static func _get_cap(held_sum: float, is_any_auto: bool) -> float:
	return maxf(1.0 - held_sum, 0.0) if is_any_auto else 1.0


static func _format_share(share: float) -> String:
	var percent := share * 100.0
	# An appropriation is a few tenths of a percent of its government's budget, or less.
	if percent > 0.0 and percent < 1.0:
		return "%.2f%%" % percent
	return "%.f%%" % percent


# [param player]'s wealth and reverse taxes, each [tax, rate, threshold], those it levies or pays.
static func _get_taxes(player: PlayerProxy) -> Array:
	var taxes := []
	for tax: int in PlayerProxy.Taxes.values():
		var rate := player.get_tax_rate(tax)
		if rate > 0.0:
			taxes.append([tax, rate, player.get_tax_threshold(tax)])
	return taxes


# [param taxes], as [method _get_taxes] gives them, in words: each its rate a year and its
# threshold, a multiple of its residents' mean wealth.
func _format_taxes(taxes: Array) -> String:
	var parts: Array[String] = []
	for entry: Array in taxes:
		var is_wealth_tax: bool = entry[0] == PlayerProxy.Taxes.TAX_WEALTH
		var rate: float = entry[1]
		var threshold: float = entry[2]
		var form := tr(&"LABEL_TAX_PAST_MEAN") if is_wealth_tax else tr(&"LABEL_TAX_SHORT_OF_MEAN")
		parts.append("%s: %s" % [tr(&"LABEL_WEALTH_TAX") if is_wealth_tax
				else tr(&"LABEL_REVERSE_TAX"), form % [IVQFormat.number(rate * 100.0, 2) + "%",
				IVQFormat.number(threshold, 2)]])
	return "    ".join(parts)


# The treasury [param account]'s rating as _format_rating takes it, or empty before its first
# settlement.
func _get_treasury_rating(player: PlayerProxy, account: int) -> Array:
	const READING_RATING := FacilityProxy.CreditReadings.READING_RATING
	const READING_SPREAD := FacilityProxy.CreditReadings.READING_SPREAD
	const READING_RATE := FacilityProxy.CreditReadings.READING_RATE
	const READING_DEBT_RATE := FacilityProxy.CreditReadings.READING_DEBT_RATE
	var rating := player.get_treasury_credit_reading(account, READING_RATING)
	if is_nan(rating):
		return []
	return [rating, player.get_treasury_credit_reading(account, READING_SPREAD),
			player.get_treasury_credit_reading(account, READING_RATE),
			player.get_treasury_credit_reading(account, READING_DEBT_RATE)]


# A borrower's [param rating], [rating, spread, rate, debt rate], in words: its credit rating, its
# spread, the rate it borrows at and the rate its debt pays, each a percent a year.
func _format_rating(rating: Array) -> String:
	const LABELS: Array[StringName] = [&"", &"LABEL_SPREAD", &"LABEL_RATE", &"LABEL_DEBT_RATE"]
	var grade: float = rating[0]
	var grade_text := NO_VALUE
	if is_finite(grade):
		var key: String = Enums.CreditRatings.keys()[int(grade)]
		grade_text = tr(key)
	var parts: Array[String] = ["%s: %s" % [tr(&"LABEL_RATING"), grade_text]]
	for i in range(1, LABELS.size()):
		var value: float = rating[i]
		var value_text := NO_VALUE
		if absf(value) < 5e-6:
			value_text = "0%"
		elif is_finite(value):
			value_text = IVQFormat.number(value * 100.0, 3) + "%"
		parts.append("%s: %s" % [tr(LABELS[i]), value_text])
	return "    ".join(parts)


# Whether [param player]'s budgets have a rest, which an agency's, given its money to spend, don't.
static func _has_rest(player: PlayerProxy) -> bool:
	return !_is_agency(player)


static func _is_agency(player: PlayerProxy) -> bool:
	return player.player_class == Enums.PlayerClasses.PLAYER_CLASS_AGENCY


# The translation key of [param player]'s treasury [param account]'s name: an agency's and a
# company's by what they are.
func _get_account_name(player: PlayerProxy, account: int) -> String:
	if player and account == Enums.Accounts.ACCOUNT_GOVERNMENT and _is_agency(player):
		return "LABEL_AGENCY_TREASURY"
	if (player and account == Enums.Accounts.ACCOUNT_CORPORATE
			and player.player_class == Enums.PlayerClasses.PLAYER_CLASS_COMPANY):
		return "LABEL_COMPANY_TREASURY"
	return _account_keys[account]


# The share of what [param facility]'s committed lines leave that its R&D is set at.
func _get_research_share(facility: FacilityProxy) -> float:
	var share := 0.0
	for resource_type in _research_resources:
		share += maxf(facility.get_inventory_research_share(resource_type), 0.0)
	return minf(share, 1.0)


# The share of what [param facility]'s committed lines leave that its expansion is set at.
func _get_expansion_share(facility: FacilityProxy) -> float:
	return maxf(facility.expansion_share, 0.0)


func _is_research_held(facility: FacilityProxy) -> bool:
	for resource_type in _research_resources:
		if facility.is_inventory_research_share_held(resource_type):
			return true
	return false


func _has_unlimited_money(proxy: Proxy) -> bool:
	if !ThreadsafeGlobal.sandbox_unlimited_money:
		return false
	var player := proxy as PlayerProxy
	if proxy is FacilityProxy:
		player = (proxy as FacilityProxy).player
	return player != null and player.human


# Holds what [param control] sets (see _collect_funding) at [param value], and refreshes the tab.
func _hold_control(control: Array, value: float) -> void:
	var proxy_name: StringName = control[1]
	var proxy := Proxy.get_proxy_by_name(proxy_name)
	if !proxy:
		return
	var index: int = control[2]
	match control[0]:
		Controls.CONTROL_BUDGET_SHARE:
			_hold_budget_share(proxy as PlayerProxy, index, value)
		Controls.CONTROL_BUDGET_TARGET:
			(proxy as PlayerProxy).hold_budget_target(index, value)
		Controls.CONTROL_EXPANSION:
			_hold_facility_share(proxy as FacilityProxy, 0, value)
		Controls.CONTROL_RESEARCH:
			_hold_facility_share(proxy as FacilityProxy, 1, value)
	_update_tab.call_deferred()


# Holds [param player]'s line kept under [param key] at [param share], its treasury's other lines
# taking up the move (FINANCIAL_MODEL.md, "Budgets"): those on auto with its rest, set as its
# AI will set them, since a paused game runs no AI, or where it has neither, every other line,
# held where it moves.
func _hold_budget_share(player: PlayerProxy, key: int, share: float) -> void:
	var account := _item_accounts[Utils.get_line_item_type(key)]
	var keys := _get_share_keys(player, account)
	var has_rest := _has_rest(player)
	var is_any_auto := has_rest
	var shares := PackedFloat64Array()
	var held_shares := PackedFloat64Array()
	for line_key in keys:
		var is_held := line_key == key or player.is_budget_share_held(line_key)
		is_any_auto = is_any_auto or !is_held
		shares.append(player.budget_shares[line_key])
		held_shares.append(share if line_key == key else (shares[-1] if is_held else NAN))
	if !is_any_auto:
		held_shares.fill(NAN)
		held_shares[keys.find(key)] = share
	var filled := Utils.get_filled_budget_shares(shares, held_shares, has_rest)
	for i in keys.size():
		if keys[i] == key or !is_any_auto:
			player.hold_budget_share(keys[i], filled[i])
		else:
			player.set_budget_share(keys[i], filled[i])


# Holds [param facility]'s expansion share, [param line] 0, or its R&D share, 1, at [param share],
# the other with its payouts taking up the move as its AI will set them, since a paused game runs
# no AI, or at an agency's facility, which has no payouts, the other alone, held where it is.
func _hold_facility_share(facility: FacilityProxy, line: int, share: float) -> void:
	var other := 1 - line
	var has_rest := _has_rest(facility.player)
	var is_other_held := (_is_research_held(facility) if other == 1
			else facility.is_expansion_share_held())
	var shares := PackedFloat64Array([_get_expansion_share(facility),
			_get_research_share(facility)])
	var held_shares := PackedFloat64Array([NAN, NAN])
	held_shares[line] = share
	if is_other_held and has_rest:
		held_shares[other] = shares[other]
	var filled := Utils.get_filled_budget_shares(shares, held_shares, has_rest)
	_set_facility_share(facility, line, filled[line], true)
	if !is_other_held or !has_rest:
		_set_facility_share(facility, other, filled[other], is_other_held)


# Sets [param facility]'s expansion share, [param line] 0, or its R&D share, 1, to [param share],
# held where [param is_held].
func _set_facility_share(facility: FacilityProxy, line: int, share: float, is_held: bool) -> void:
	if line == 0:
		if is_held:
			facility.hold_expansion_share(share)
		else:
			facility.set_expansion_share(share)
		return
	var sum := 0.0
	for resource_type in _research_resources:
		sum += maxf(facility.get_inventory_research_share(resource_type), 0.0)
	for resource_type in _research_resources:
		var resource_share := share / _research_resources.size()
		if sum > 0.0:
			var current := maxf(facility.get_inventory_research_share(resource_type), 0.0)
			resource_share = share * current / sum
		resource_share = clampf(resource_share, 0.0, 1.0)
		if is_held:
			facility.hold_inventory_research_share(resource_type, resource_share)
		else:
			facility.set_inventory_research_share(resource_type, resource_share)


# Returns what [param control] sets to its AI where [param auto], or holds it at what it is set at,
# and refreshes the tab.
func _set_control_auto(control: Array, auto: bool) -> void:
	var proxy_name: StringName = control[1]
	var proxy := Proxy.get_proxy_by_name(proxy_name)
	if !proxy:
		return
	var index: int = control[2]
	match control[0]:
		Controls.CONTROL_BUDGET_SHARE:
			var player := proxy as PlayerProxy
			if auto:
				player.release_budget_share(index)
			else:
				player.hold_budget_share(index, player.get_budget_share(index))
		Controls.CONTROL_BUDGET_TARGET:
			var player := proxy as PlayerProxy
			if auto:
				player.release_budget_target(index)
			else:
				var budget := player.get_budget(index)
				player.hold_budget_target(index, budget if budget >= 0.0 else 0.0)
		Controls.CONTROL_EXPANSION:
			var facility := proxy as FacilityProxy
			if auto:
				facility.release_expansion_share()
			else:
				facility.hold_expansion_share(_get_expansion_share(facility))
		Controls.CONTROL_RESEARCH:
			var facility := proxy as FacilityProxy
			for resource_type in _research_resources:
				if auto:
					facility.release_inventory_research_share(resource_type)
				else:
					facility.hold_inventory_research_share(resource_type,
							clampf(facility.get_inventory_research_share(resource_type), 0.0, 1.0))
	_update_tab.call_deferred()



# A Funding subtab line's name, as _get_leaf_name takes it: a treasury's funding of a facility by
# the facility's short name, a polity's appropriation of an agency by the agency, and any other as
# _get_line_name names it.
func _get_funding_line_name(item: int, key: int) -> Variant:
	if item == _item_appropriations_paid:
		var name_pair: Array = _get_line_name(item, key)
		return [&"LABEL_APPROPRIATIONS", name_pair[1]]
	if !_funding_items.has(item):
		return _get_line_name(item, key)
	var facility_id := Utils.get_line_item_counterparty(key)
	var facility_proxies := Proxy.proxy_bus.facility_proxies
	var facility_name := str(facility_id)
	if facility_id < facility_proxies.size() and facility_proxies[facility_id]:
		facility_name = facility_proxies[facility_id].short_name
	return [&"LABEL_HOLDINGS", facility_name]


# A line's name, as _get_leaf_name takes it: [param item]'s translation key where it is kept once,
# or that and its counterparty's name where it is kept per counterparty.
func _get_line_name(item: int, key: int) -> Variant:
	var keyed_by := _item_keyed_bys[item]
	if keyed_by == -1:
		return _item_keys[item]
	var counterparties: Array = Proxy.proxy_bus.facility_proxies
	if keyed_by == Enums.Counterparties.COUNTERPARTY_PLAYER:
		counterparties = Proxy.proxy_bus.player_proxies
	var counterparty_id := Utils.get_line_item_counterparty(key)
	var counterparty_name := str(counterparty_id)
	if counterparty_id < counterparties.size():
		var counterparty: Proxy = counterparties[counterparty_id]
		if counterparty:
			counterparty_name = counterparty.gui_name if counterparty.gui_name else String(
					counterparty.name)
	return [_item_keys[item], counterparty_name]


func _is_key_before(a: int, b: int) -> bool:
	var type_a := Utils.get_line_item_type(a)
	var type_b := Utils.get_line_item_type(b)
	return type_a < type_b or (type_a == type_b and a < b)


# ******************************** MAIN THREAD ********************************

func _show_placeholder() -> void:
	_show_only(_tab_container)


func _update_tab_display(target_name: StringName, statement: int, ordinal_qtr: int,
		groups: Array, footer: Array, account_groups: Array) -> void:
	_show_only(_tab_container)

	if target_name != _display_name or statement != _display_statement:
		_window_offset = 0
	_display_name = target_name
	_display_statement = statement
	_display_ordinal_qtr = ordinal_qtr
	_display_groups = groups
	_display_footer = footer
	_display_account_groups = account_groups

	_render_current()


func _render_current() -> void:
	var statement := _display_statement
	var scroll: ScrollContainer = _scrolls[statement]
	var header: BudgetHeaderRow = _headers[statement]
	var footer_group: BudgetGroup = _footers[statement]
	var empty_label: Label = _empty_labels[statement]

	if (_display_groups.is_empty() and _display_footer.is_empty()
			and _display_account_groups.is_empty()):
		header.hide()
		scroll.hide()
		footer_group.hide()
		empty_label.show()
		return
	empty_label.hide()
	scroll.show()
	header.show()

	var total_quarters := _get_total_quarters()
	var max_offset := maxi(0, total_quarters - n_visible_quarters)
	_window_offset = clampi(_window_offset, 0, max_offset)
	header.set_header(tr(&"LABEL_USD"), _quarter_labels(total_quarters),
			_window_offset > 0, _window_offset < max_offset)

	_render_groups(_content_vboxes[statement], _display_groups)
	if _display_footer.is_empty():
		footer_group.hide()
	else:
		var footer_name: String = _display_footer[0]
		var footer_series: PackedFloat64Array = _display_footer[1]
		footer_group.set_group(tr(footer_name), _format_cells(footer_series), [])
		footer_group.show()
	_render_groups(_account_vboxes[statement], _display_account_groups)


# Shows [param groups] in [param content]'s BudgetGroups, reusing them or creating more, and
# hides those left over.
func _render_groups(content: VBoxContainer, groups: Array) -> void:
	var n_groups := groups.size()
	var n_children := content.get_child_count()
	while n_children < n_groups:
		content.add_child(BudgetGroup.new(_memory, label_width, column_width, arrow_width,
				n_visible_quarters, _fold_icon_substitute))
		n_children += 1
	var i := 0
	while i < n_groups:
		var group_data: Array = groups[i]
		var title: String = group_data[0]
		var subtotal_series: PackedFloat64Array = group_data[1]
		var leaf_rows: Array = group_data[2]
		var formatted_leaves := []
		for leaf_row: Array in leaf_rows:
			var leaf_series: PackedFloat64Array = leaf_row[1]
			formatted_leaves.append([_get_leaf_name(leaf_row[0]), _format_cells(leaf_series)])
		var budget_group: BudgetGroup = content.get_child(i)
		budget_group.set_group(tr(title), _format_cells(subtotal_series), formatted_leaves)
		budget_group.show()
		i += 1
	while i < n_children:
		var unused_group: Control = content.get_child(i)
		unused_group.hide()
		i += 1


# A leaf's name: [param leaf_name] where a translation key, which its Label translates, or the
# item and its counterparty where a pair of them.
func _get_leaf_name(leaf_name: Variant) -> String:
	if leaf_name is String:
		var translation_key: String = leaf_name
		return translation_key
	var pair: Array = leaf_name
	var item_key: String = pair[0]
	var counterparty_name: String = pair[1]
	return "%s: %s" % [tr(item_key), tr(counterparty_name)]


func _shift_window(direction: int) -> void:
	_window_offset += direction
	_render_current()


func _get_total_quarters() -> int:
	if !_display_groups.is_empty():
		var group_data: Array = _display_groups[0]
		var series: PackedFloat64Array = group_data[1]
		return series.size()
	if !_display_footer.is_empty():
		var series: PackedFloat64Array = _display_footer[1]
		return series.size()
	if !_display_account_groups.is_empty():
		var group_data: Array = _display_account_groups[0]
		var series: PackedFloat64Array = group_data[1]
		return series.size()
	return 0


# Maps left-to-right column index to its series index, given the visible window
# (newest at right, scrolled back by _window_offset). Returns -1 for a column
# with no quarter (when fewer quarters exist than columns).
func _column_series_index(column: int, total_quarters: int) -> int:
	var newest_visible := total_quarters - 1 - _window_offset
	var index := newest_visible - (n_visible_quarters - 1 - column)
	return index if index >= 0 and index < total_quarters else -1


func _format_cells(series: PackedFloat64Array) -> PackedStringArray:
	var total_quarters := series.size()
	var cells := PackedStringArray()
	cells.resize(n_visible_quarters)
	for column in n_visible_quarters:
		var index := _column_series_index(column, total_quarters)
		cells[column] = _format_money(series[index]) if index != -1 else ""
	return cells


func _quarter_labels(total_quarters: int) -> PackedStringArray:
	var labels := PackedStringArray()
	labels.resize(n_visible_quarters)
	for column in n_visible_quarters:
		var index := _column_series_index(column, total_quarters)
		if index == -1:
			labels[column] = ""
			continue
		var ordinal := _display_ordinal_qtr - (total_quarters - 1 - index)
		labels[column] = _format_quarter(ordinal)
	return labels


func _format_quarter(ordinal_qtr: int) -> String:
	# Year shown only on Q1 to keep the header uncluttered (e.g. "2025Q1", "Q2").
	var quarter := ordinal_qtr % 4 + 1
	if quarter == 1:
		@warning_ignore("integer_division")
		var year := ordinal_qtr / 4
		return "%dQ1" % year
	return "Q%d" % quarter


func _update_funding_display(panels: Array) -> void:
	_show_only(_tab_container)
	if panels.is_empty():
		_funding_header.hide()
		_funding_scroll.hide()
		_funding_empty_label.show()
		return
	_funding_empty_label.hide()
	_funding_scroll.show()
	_funding_header.show()

	_funding_header.set_unit("%s %s" % [tr(&"LABEL_USD"), tr(&"LABEL_A_YEAR")])
	var has_controls := false
	for panel: Array in panels:
		var panel_control: Array = panel[4]
		var panel_rows: Array = panel[3]
		has_controls = has_controls or !panel_control.is_empty()
		for row: Array in panel_rows:
			var row_control: Array = row[5]
			has_controls = has_controls or !row_control.is_empty()
	_funding_header.set_auto_column(has_controls)

	var n_rows := 0
	for panel: Array in panels:
		var total: float = panel[1]
		var committed_rows: Array = panel[2]
		var discretionary_rows: Array = panel[3]
		var panel_control: Array = panel[4]
		var is_budget := !is_nan(total)
		var title_row := _get_funding_row(n_rows, has_controls)
		title_row.set_title(_get_leaf_name(panel[0]), _format_money(total) if is_budget else "",
				panel_control)
		if !panel_control.is_empty():
			var budget_total: float = panel_control[4]
			title_row.set_total_edit(_format_money(budget_total))
		n_rows += 1
		var taxes: Array = panel[5] if panel.size() > 5 else []
		if !taxes.is_empty():
			_get_funding_row(n_rows, has_controls).set_section(_format_taxes(taxes))
			n_rows += 1
		var rating: Array = panel[6] if panel.size() > 6 else []
		if !rating.is_empty():
			_get_funding_row(n_rows, has_controls).set_section(_format_rating(rating),
					tr(&"HINT_CREDIT_RATING"))
			n_rows += 1
		if !committed_rows.is_empty():
			_get_funding_row(n_rows, has_controls).set_section(tr(&"LABEL_COMMITTED"))
			n_rows += 1
			for row: Array in committed_rows:
				_set_funding_line(_get_funding_row(n_rows, has_controls), row)
				n_rows += 1
		if is_budget:
			_get_funding_row(n_rows, has_controls).set_section(tr(&"LABEL_DISCRETIONARY"))
			n_rows += 1
		for row: Array in discretionary_rows:
			_set_funding_line(_get_funding_row(n_rows, has_controls), row)
			n_rows += 1
	for i in range(n_rows, _funding_rows.get_child_count()):
		var unused_row: Control = _funding_rows.get_child(i)
		unused_row.hide()


# The Funding subtab's row [param index], made where there are fewer, and shown, with the Auto
# column where [param has_controls].
func _get_funding_row(index: int, has_controls: bool) -> FundingRow:
	while _funding_rows.get_child_count() <= index:
		var new_row := FundingRow.new(label_width, column_width, bar_width, auto_width,
				SUBGROUP_INDENT)
		new_row.control_held.connect(_on_control_held)
		new_row.control_auto_set.connect(_on_control_auto_set)
		new_row.total_submitted.connect(_on_total_submitted)
		_funding_rows.add_child(new_row)
	var row: FundingRow = _funding_rows.get_child(index)
	row.set_auto_column(has_controls)
	row.show()
	return row


func _set_funding_line(row: FundingRow, data: Array) -> void:
	var share: float = data[1]
	var line: float = data[2]
	var draws: PackedFloat64Array = data[3]
	var base: float = data[4]
	var share_text := NO_VALUE
	if is_inf(share):
		share_text = UNBOUNDED
	elif !is_nan(share):
		share_text = _format_share(share)
	var control: Array = data[5]
	row.set_line(_get_leaf_name(data[0]), share, share_text, _format_money(line), control)
	row.set_draws(_get_drawn_share(draws[0], base), _get_drawn_share(draws[1], base),
			_format_money(draws[0]), _format_money(draws[1]))


func _format_money(value: float) -> String:
	if is_nan(value):
		return NO_VALUE
	if is_inf(value):
		return UNBOUNDED
	return IVQFormat.metric_number(value * _usd_inv)


# The money [param text] gives in the form _format_money writes, or NAN where it gives none.
func _parse_money(text: String) -> float:
	var number := text.strip_edges()
	var exponent := 0
	if !number.is_empty():
		var prefix_index := IVQFormat.prefix_symbols.find(number.right(1))
		if prefix_index != -1:
			exponent = 3 * (prefix_index - IVQFormat.prefix_symbols.find(""))
			number = number.left(-1).strip_edges()
	if !number.is_valid_float():
		return NAN
	return number.to_float() * 10.0 ** exponent / _usd_inv


func _on_control_held(control: Array, value: float) -> void:
	if !IVStateManager.is_threads_allowed():
		return
	MainThreadGlobal.call_proxy_thread(_hold_control.bind(control, value))


func _on_control_auto_set(control: Array, auto: bool) -> void:
	if !IVStateManager.is_threads_allowed():
		return
	MainThreadGlobal.call_proxy_thread(_set_control_auto.bind(control, auto))


func _on_total_submitted(control: Array, text: String) -> void:
	var value := _parse_money(text)
	if value >= 0.0:
		_on_control_held(control, value)


# ****************************** INNER CLASSES ********************************
# Columns are right-anchored. Foldable groups are full width, with the name on
# the native title and only the value cells in a right-aligned title control, so
# column position is independent of the title text. Leaf rows (in the foldable
# body) and the title cells share the in-scroll right edge. The header sits
# outside the scroll, so a trailing scroll_correction spacer pushes its columns
# in to match the content past the vertical scrollbar. (Pattern mirrors
# itab_operations.gd.)

class BudgetHeaderRow extends HBoxContainer:
	# Grid header (outside the scroll): the USD unit label fills the left; the
	# "<" / ">" shift buttons flank the per-quarter labels; a trailing spacer
	# offsets the columns to clear the scrollbar.

	signal shift_requested(direction: int)  # +1 toward newer, -1 toward older

	var _indent_spacer := Control.new()
	var _unit_label := Label.new()
	var _older_button := Button.new()
	var _newer_button := Button.new()
	var _trailing_spacer := Control.new()
	var _cells: Array[Label] = []
	var _label_width: float
	var _column_width: float
	var _arrow_width: float
	var _foldable_indent: float
	var _scroll_correction: float


	func _init(label_width: float, column_width: float, arrow_width: float, foldable_indent: float,
			scroll_correction: float, n_columns: int) -> void:
		_label_width = label_width
		_column_width = column_width
		_arrow_width = arrow_width
		_foldable_indent = foldable_indent
		_scroll_correction = scroll_correction
		size_flags_horizontal = SIZE_FILL
		add_theme_constant_override(&"separation", 0)  # explicit gutters/widths only
		add_child(_indent_spacer)
		_unit_label.clip_text = true
		_unit_label.size_flags_horizontal = SIZE_EXPAND_FILL
		add_child(_unit_label)
		_older_button.text = "<"
		_older_button.pressed.connect(_on_older_pressed)
		add_child(_older_button)
		_cells.resize(n_columns)
		for c in n_columns:
			var cell := Label.new()
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.clip_text = true
			add_child(cell)
			_cells[c] = cell
		_newer_button.text = ">"
		_newer_button.pressed.connect(_on_newer_pressed)
		add_child(_newer_button)
		add_child(_trailing_spacer)
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_header(unit_text: String, quarter_labels: PackedStringArray,
			can_go_newer: bool, can_go_older: bool) -> void:
		_unit_label.text = unit_text
		for c in _cells.size():
			_cells[c].text = quarter_labels[c]
		_newer_button.disabled = !can_go_newer
		_older_button.disabled = !can_go_older


	func _on_older_pressed() -> void:
		shift_requested.emit(1)


	func _on_newer_pressed() -> void:
		shift_requested.emit(-1)


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		_indent_spacer.custom_minimum_size.x = _foldable_indent * multiplier
		_older_button.custom_minimum_size.x = _arrow_width * multiplier
		_newer_button.custom_minimum_size.x = _arrow_width * multiplier
		_trailing_spacer.custom_minimum_size.x = _scroll_correction * multiplier
		var cell_width := _column_width * multiplier
		for cell in _cells:
			cell.custom_minimum_size.x = cell_width


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)


class BudgetGroup extends FoldableContainer:
	# Foldable subtotal group: the native title shows the group name; a right-aligned
	# title control shows the per-quarter subtotal cells; it expands to its
	# leaf rows. Full width, so the right-aligned cells sit at the content's right edge
	# regardless of title length — keeping columns aligned across groups. A group with
	# no leaves gets a blank fold-icon substitute (preserving the title's left lead) and
	# can't be unfolded.

	var _rows_vbox := VBoxContainer.new()
	var _cells: Array[Label] = []
	var _left_gutter := Control.new()
	var _right_gutter := Control.new()
	var _memory: Dictionary
	var _fold_icon_substitute: Texture2D
	var _label_width: float
	var _column_width: float
	var _arrow_width: float
	var _n_columns: int
	var _memory_key: String
	var _singular: bool


	func _init(memory: Dictionary, label_width: float, column_width: float, arrow_width: float,
			n_columns: int, fold_icon_substitute: Texture2D) -> void:
		_memory = memory
		_label_width = label_width
		_column_width = column_width
		_arrow_width = arrow_width
		_n_columns = n_columns
		_fold_icon_substitute = fold_icon_substitute
		size_flags_horizontal = SIZE_FILL  # full width; cells right-align to the content edge
		# Value cells go in a right-aligned title control (FoldableContainer's
		# native arrangement); the name uses the native title (see set_group).
		var block := HBoxContainer.new()
		block.add_theme_constant_override(&"separation", 0)  # explicit gutters/widths only
		block.add_child(_left_gutter)
		_cells.resize(n_columns)
		for c in n_columns:
			var cell := Label.new()
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.clip_text = true
			block.add_child(cell)
			_cells[c] = cell
		block.add_child(_right_gutter)
		add_title_bar_control(block)
		add_child(_rows_vbox)
		folding_changed.connect(_on_folding_changed)
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_group(title_text: String, cells: PackedStringArray, leaf_rows: Array) -> void:
		title = title_text  # native title, left-aligned after the fold-icon
		for c in _cells.size():
			_cells[c].text = cells[c]
		_memory_key = title_text
		if leaf_rows.is_empty():
			add_theme_icon_override(&"folded_arrow", _fold_icon_substitute)
			_singular = true
			folded = true
		else:
			remove_theme_icon_override(&"folded_arrow")
			_singular = false
			folded = _memory.get(_memory_key, true)  # start closed

		var n_rows := leaf_rows.size()
		var n_children := _rows_vbox.get_child_count()
		while n_children < n_rows:
			_rows_vbox.add_child(BudgetRow.new(_label_width, _column_width, _arrow_width,
					_n_columns, SUBGROUP_INDENT))
			n_children += 1
		var i := 0
		while i < n_rows:
			var row_data: Array = leaf_rows[i]
			var row_name: String = row_data[0]
			var row_cells: PackedStringArray = row_data[1]
			var row: BudgetRow = _rows_vbox.get_child(i)
			row.set_row(row_name, row_cells)
			row.show()
			i += 1
		while i < n_children:
			var unused_row: Control = _rows_vbox.get_child(i)
			unused_row.hide()
			i += 1


	func _on_folding_changed(is_folded_: bool) -> void:
		if !_singular:
			_memory[_memory_key] = is_folded_
			return
		if !is_folded_:  # a no-leaf group can't be unfolded
			fold()


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		_left_gutter.custom_minimum_size.x = _arrow_width * multiplier
		_right_gutter.custom_minimum_size.x = _arrow_width * multiplier
		var cell_width := _column_width * multiplier
		for cell in _cells:
			cell.custom_minimum_size.x = cell_width


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)


class BudgetRow extends HBoxContainer:
	# One leaf account line. The name fills the left; the gutter-flanked value cells
	# hug the right so they line up with the foldable's right-aligned subtotal cells.

	var _indent_spacer := Control.new()
	var _name_label := Label.new()
	var _left_gutter := Control.new()
	var _right_gutter := Control.new()
	var _cells: Array[Label] = []
	var _label_width: float
	var _column_width: float
	var _arrow_width: float
	var _indent: float


	func _init(label_width: float, column_width: float, arrow_width: float, n_columns: int,
			indent: float) -> void:
		_label_width = label_width
		_column_width = column_width
		_arrow_width = arrow_width
		_indent = indent
		size_flags_horizontal = SIZE_FILL
		add_theme_constant_override(&"separation", 0)  # explicit gutters/widths only
		add_child(_indent_spacer)
		_name_label.clip_text = true
		_name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		add_child(_name_label)
		add_child(_left_gutter)
		_cells.resize(n_columns)
		for c in n_columns:
			var cell := Label.new()
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.clip_text = true
			add_child(cell)
			_cells[c] = cell
		add_child(_right_gutter)
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_row(name_text: String, cells: PackedStringArray) -> void:
		_name_label.text = name_text
		for c in _cells.size():
			_cells[c].text = cells[c]


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		_indent_spacer.custom_minimum_size.x = _indent * multiplier
		_name_label.custom_minimum_size.x = (_label_width - _indent) * multiplier
		_left_gutter.custom_minimum_size.x = _arrow_width * multiplier
		_right_gutter.custom_minimum_size.x = _arrow_width * multiplier
		var cell_width := _column_width * multiplier
		for cell in _cells:
			cell.custom_minimum_size.x = cell_width


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)


class FundingHeaderRow extends HBoxContainer:
	# The Funding subtab's header (outside the scroll): the USD unit label fills the left, above
	# the bars; the column titles sit over the Auto checkboxes, where any, and the cells, and a
	# trailing spacer offsets them to clear the scrollbar.

	var _unit_label := Label.new()
	var _auto_label := Label.new()
	var _bar_spacer := Control.new()
	var _trailing_spacer := Control.new()
	var _cells: Array[Label] = []
	var _column_width: float
	var _bar_width: float
	var _auto_width: float
	var _scroll_correction: float


	func _init(column_width: float, bar_width: float, auto_width: float,
			scroll_correction: float) -> void:
		_column_width = column_width
		_bar_width = bar_width
		_auto_width = auto_width
		_scroll_correction = scroll_correction
		size_flags_horizontal = SIZE_FILL
		add_theme_constant_override(&"separation", 0)  # explicit gutters/widths only
		_unit_label.clip_text = true
		_unit_label.size_flags_horizontal = SIZE_EXPAND_FILL
		add_child(_unit_label)
		_auto_label.text = &"LABEL_AUTO"
		_auto_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_auto_label.clip_text = true
		_auto_label.hide()
		add_child(_auto_label)
		add_child(_bar_spacer)
		for title: StringName in [&"LABEL_SHARE", &"LABEL_LINE"]:
			var cell := Label.new()
			cell.text = title
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.clip_text = true
			add_child(cell)
			_cells.append(cell)
		add_child(_trailing_spacer)
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_unit(unit_text: String) -> void:
		_unit_label.text = unit_text


	func set_auto_column(shown: bool) -> void:
		_auto_label.visible = shown


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		_auto_label.custom_minimum_size.x = _auto_width * multiplier
		_bar_spacer.custom_minimum_size.x = _bar_width * multiplier
		_trailing_spacer.custom_minimum_size.x = _scroll_correction * multiplier
		for cell in _cells:
			cell.custom_minimum_size.x = _column_width * multiplier


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)


class FundingRow extends HBoxContainer:
	# One row of the Funding subtab: a budget's title and what it has to spend, a section's name,
	# or a line with its bar, share and line. The name fills the left and the
	# cells hug the right, under the header's. A line or a budget its human can set has an Auto
	# checkbox; unchecked, the line's bar drags, and the budget's total is typed in.

	signal control_held(control: Array, value: float)
	signal control_auto_set(control: Array, auto: bool)
	signal total_submitted(control: Array, text: String)

	var _indent_spacer := Control.new()
	var _name_label := Label.new()
	var _auto_cell := CenterContainer.new()
	var _auto_box := CheckBox.new()
	var _bar: FundingBar
	var _cells: Array[Label] = []
	var _total_edit := LineEdit.new()
	var _control: Array = []
	var _label_width: float
	var _column_width: float
	var _auto_width: float
	var _indent: float
	var _row_indent := 0.0


	func _init(label_width: float, column_width: float, bar_width: float, auto_width: float,
			indent: float) -> void:
		_label_width = label_width
		_column_width = column_width
		_auto_width = auto_width
		_indent = indent
		size_flags_horizontal = SIZE_FILL
		add_theme_constant_override(&"separation", 0)  # explicit gutters/widths only
		add_child(_indent_spacer)
		_name_label.clip_text = true
		_name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		add_child(_name_label)
		_auto_box.tooltip_text = &"HINT_AUTO"
		_auto_box.toggled.connect(_on_auto_toggled)
		_auto_cell.add_child(_auto_box)
		_auto_cell.hide()
		add_child(_auto_cell)
		_bar = FundingBar.new(bar_width)
		_bar.share_dragged.connect(_on_share_dragged)
		_bar.share_set.connect(_on_share_set)
		add_child(_bar)
		for i in 2:
			var cell := Label.new()
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.clip_text = true
			add_child(cell)
			_cells.append(cell)
		# The total's cell, typed in where its budget is held.
		_total_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_total_edit.text_submitted.connect(_on_total_submitted)
		_total_edit.hide()
		add_child(_total_edit)
		move_child(_total_edit, _cells[1].get_index())
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_auto_column(shown: bool) -> void:
		_auto_cell.visible = shown


	func set_title(title_text: String, total_text: String, control: Array) -> void:
		_set_texts(0.0, title_text, ["", total_text])
		_set_control(control)
		_bar.hide()
		var is_held: bool = !control.is_empty() and control[3]
		_cells[1].visible = !is_held
		_total_edit.visible = is_held


	# Sets the text of the total's cell where its budget is held, unless it is being typed in.
	func set_total_edit(total_text: String) -> void:
		if !_total_edit.has_focus():
			_total_edit.text = total_text


	func set_section(section_text: String, tooltip := "") -> void:
		_set_texts(_indent, section_text, ["", ""], tooltip)
		_set_control([])
		_bar.hide()
		_cells[1].show()
		_total_edit.hide()


	func set_line(name_text: String, share: float, share_text: String, line_text: String,
			control: Array) -> void:
		_set_texts(2.0 * _indent, name_text, [share_text, line_text])
		_set_control(control)
		var is_held: bool = !control.is_empty() and control[3]
		var cap: float = control[4] if is_held else NAN
		_bar.set_draggable(is_held, cap)
		_bar.set_share(share)
		_bar.show()
		_cells[1].show()
		_total_edit.hide()


	# Marks the line's bar where it drew last quarter and where this quarter's pace puts it, each a
	# share on the bar's scale, and names both in its tooltip.
	func set_draws(last_share: float, trend_share: float, last_text: String,
			trend_text: String) -> void:
		_bar.set_draws(last_share, trend_share, last_text, trend_text)


	func _set_control(control: Array) -> void:
		_control = control
		_auto_box.visible = !control.is_empty()
		if !control.is_empty():
			var is_held: bool = control[3]
			_auto_box.set_pressed_no_signal(!is_held)


	func _set_texts(row_indent: float, name_text: String, cell_texts: Array[String],
			tooltip := "") -> void:
		_name_label.text = name_text
		_name_label.tooltip_text = tooltip
		_name_label.mouse_filter = MOUSE_FILTER_PASS if tooltip else MOUSE_FILTER_IGNORE
		for i in _cells.size():
			_cells[i].text = cell_texts[i]
		if row_indent != _row_indent:
			_row_indent = row_indent
			var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
			_resize(gui_size)


	func _on_auto_toggled(toggled_on: bool) -> void:
		if !_control.is_empty():
			control_auto_set.emit(_control, toggled_on)


	func _on_share_dragged(share: float) -> void:
		_cells[0].text = ITabBudget._format_share(share)


	func _on_share_set(share: float) -> void:
		if !_control.is_empty():
			control_held.emit(_control, share)


	func _on_total_submitted(text: String) -> void:
		_total_edit.release_focus()
		if !_control.is_empty():
			total_submitted.emit(_control, text)


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		_indent_spacer.custom_minimum_size.x = _row_indent * multiplier
		_name_label.custom_minimum_size.x = (_label_width - _row_indent) * multiplier
		_auto_cell.custom_minimum_size.x = _auto_width * multiplier
		_total_edit.custom_minimum_size.x = _column_width * multiplier
		for cell in _cells:
			cell.custom_minimum_size.x = _column_width * multiplier


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)


class FundingBar extends Control:
	# A line as a horizontal bar: its share, from empty to the full width at 1.0, marked on the same
	# scale where it drew last quarter and where its current trend, this quarter's pace, puts it. A
	# line that funds all its counterparty lacks, an INF share, is an outline across the width. A
	# draggable bar's share follows the mouse, up to its cap, while a button is held, and is set on
	# release. Its tooltip is a legend of its colors with both draws.

	signal share_dragged(share: float)
	signal share_set(share: float)

	const TRACK_COLOR := Color(1.0, 1.0, 1.0, 0.08)
	const SET_COLOR := Color(0.75, 0.75, 0.75)
	const LAST_COLOR := Color(0.42, 0.42, 0.42)
	const TREND_COLOR := Color(1.0, 0.75, 0.2)
	const DRAGGABLE_COLOR := Color(0.53, 0.81, 0.98, 0.6)
	const LAST_WIDTH := 2.0
	const TREND_WIDTH := 3.0

	var _share := NAN
	var _last_share := NAN
	var _trend_share := NAN
	var _last_text := ""
	var _trend_text := ""
	var _bar_width: float
	var _cap := NAN
	var _is_dragging := false


	func _init(bar_width: float) -> void:
		_bar_width = bar_width
		mouse_filter = MOUSE_FILTER_PASS
		tooltip_text = " " # shows the legend, which replaces it
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_share(share: float) -> void:
		if _is_dragging or is_same(share, _share):
			return
		_share = share
		queue_redraw()


	func set_draws(last_share: float, trend_share: float, last_text: String,
			trend_text: String) -> void:
		_last_text = last_text
		_trend_text = trend_text
		if is_same(last_share, _last_share) and is_same(trend_share, _trend_share):
			return
		_last_share = last_share
		_trend_share = trend_share
		queue_redraw()


	# Lets the bar drag up to [param cap] where [param draggable].
	func set_draggable(draggable: bool, cap: float) -> void:
		var is_draggable := mouse_filter == MOUSE_FILTER_STOP
		if draggable == is_draggable and is_same(cap, _cap):
			return
		_cap = cap
		mouse_filter = MOUSE_FILTER_STOP if draggable else MOUSE_FILTER_PASS
		mouse_default_cursor_shape = CURSOR_HSIZE if draggable else CURSOR_ARROW
		if !draggable:
			_is_dragging = false
		queue_redraw()


	func _make_custom_tooltip(_for_text: String) -> Object:
		var legend := VBoxContainer.new()
		for item: Array in [
			[SET_COLOR, 24.0, tr(&"LABEL_SET")],
			[LAST_COLOR, LAST_WIDTH, "%s: %s" % [tr(&"LABEL_LAST_QUARTER"), _last_text]],
			[TREND_COLOR, TREND_WIDTH, "%s: %s" % [tr(&"LABEL_CURRENT_TREND"), _trend_text]],
		]:
			var style := StyleBoxFlat.new()
			style.bg_color = item[0]
			var swatch := Panel.new()
			var swatch_width: float = item[1]
			swatch.custom_minimum_size = Vector2(swatch_width, 12.0)
			swatch.add_theme_stylebox_override(&"panel", style)
			var swatch_cell := CenterContainer.new()
			swatch_cell.custom_minimum_size.x = 24.0
			swatch_cell.add_child(swatch)
			var label := Label.new()
			label.text = item[2]
			var row := HBoxContainer.new()
			row.add_child(swatch_cell)
			row.add_child(label)
			legend.add_child(row)
		return legend


	func _gui_input(event: InputEvent) -> void:
		if mouse_filter != MOUSE_FILTER_STOP:
			return
		var button_event := event as InputEventMouseButton
		if button_event and button_event.button_index == MOUSE_BUTTON_LEFT:
			if button_event.pressed:
				_is_dragging = true
				_drag_to(button_event.position.x)
			elif _is_dragging:
				_is_dragging = false
				share_set.emit(_share)
			accept_event()
			return
		var motion_event := event as InputEventMouseMotion
		if motion_event and _is_dragging:
			_drag_to(motion_event.position.x)
			accept_event()


	func _drag_to(x: float) -> void:
		var share := clampf((x - size.x * 0.05) / (size.x * 0.9), 0.0, 1.0)
		if share > _cap:
			share = _cap
		_share = share
		queue_redraw()
		share_dragged.emit(share)


	func _draw() -> void:
		var left := size.x * 0.05
		var span := size.x * 0.9
		var height := size.y * 0.5
		var top := (size.y - height) * 0.5
		draw_rect(Rect2(left, top, span, height), TRACK_COLOR)
		if is_inf(_share):
			draw_rect(Rect2(left, top, span, height), SET_COLOR, false, 1.0)
		elif !is_nan(_share):
			draw_rect(Rect2(left, top, span * clampf(_share, 0.0, 1.0), height), SET_COLOR)
		if mouse_filter == MOUSE_FILTER_STOP:
			draw_rect(Rect2(left, top, span, height), DRAGGABLE_COLOR, false, 1.0)
		var marker_top := size.y * 0.15
		var marker_height := size.y * 0.7
		if !is_nan(_last_share):
			var x := left + span * clampf(_last_share, 0.0, 1.0)
			draw_rect(Rect2(x - LAST_WIDTH * 0.5, marker_top, LAST_WIDTH, marker_height),
					LAST_COLOR)
		if !is_nan(_trend_share):
			var x := left + span * clampf(_trend_share, 0.0, 1.0)
			draw_rect(Rect2(x - TREND_WIDTH * 0.5, marker_top, TREND_WIDTH, marker_height),
					TREND_COLOR)


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		custom_minimum_size.x = _bar_width * multiplier


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)
