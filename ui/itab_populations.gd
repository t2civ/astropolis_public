# itab_populations.gd
# This file is part of Astropolis
# https://t2civ.com
# *****************************************************************************
# Copyright 2019-2026 Charlie Whitfield; ALL RIGHTS RESERVED
# Astropolis is a registered trademark of Charlie Whitfield in the US
# *****************************************************************************
class_name ITabPopulations
extends MarginContainer

## "Populations" tab subpanel for [InfoPanel]. Shows the residents of the selection, a facility
## or the facilities a locus, player or join aggregates, one population type at a time or, where
## several live, all together, in four views.
##
## [b]Demog[/b]: the head count, the share in each life stage, and the vital rates with the movers
## who arrived and left; a type's life stages unfold to its age groups. [b]Needs[/b]: how well
## each need is met, by tier; at a
## facility, a type's needs unfold to their satisfiers, with the facility's unmet rate and local
## price for each. [b]Means[/b]: the residents' wealth, what it buys and how unevenly it is
## held, the price level of their wants, and the money that moves their wealth: what their work
## was paid, what they spent and what their facility's owners' settlement paid them. [b]Work[/b]:
## what an hour of their work makes and the schooling the workforce holds, which
## unfolds to each age group's, the hours they offer and those left idle, and what an hour is
## paid, against the price of work at a facility. All together
## shows a column for each type and one for all of them, where a type with no want for a need
## reads "·". A locus with one facility shows as
## that facility. Header and row tooltips define the values; the model behind them is
## POPULATION_MODEL.md.

const SCENE := "res://public/ui/itab_populations.tscn"  ## Scene file for instancing.

enum {
	TAB_DEMOGRAPHY,
	TAB_NEEDS,
	TAB_MEANS,
	TAB_WORK,
}

enum {
	TONE_NORMAL,
	TONE_WARNING,
	TONE_ALERT,
}

const N_CELLS := 5
const MAX_TYPE_COLUMNS := N_CELLS - 1 ## The most types shown together, most populous first.
const SUBGROUP_INDENT := 25

const TAB_NAMES: Array[StringName] = [ # by TAB_; node names auto-translate as tab titles
	&"TAB_POP_DEMOGRAPHY",
	&"TAB_POP_NEEDS",
	&"TAB_POP_MEANS",
	&"TAB_POP_WORK",
]
const STAGE_TEXTS: Array[String] = ["Young", "Adult", "Elder"] # by Enums.LifeStages
const TIER_TEXTS: Array[String] = ["Existence", "Wellbeing", "Fulfillment"] # by Enums.NeedTiers
const TIER_TOOLTIPS: Array[String] = [ # by Enums.NeedTiers
	"Without it an individual stops, within weeks. Below its type's threshold, people starve.",
	"Going without is chronic: shorter lives and a push to leave, over years.",
	"What sentient beings require. Going without means fewer children and less able workers.",
]
const TYPE_COLUMN_TOOLTIPS: Array[String] = [ # by TAB_
	"Heads, their shares by life stage, and the vital rates.",
	("The share of the want for each need that was met, smoothed over about a month for an"
			+ "\nexistence need and a quarter for the others."),
	"Wealth and what it buys, and the money that moves the wealth.",
	("What an hour of work makes and the schooling behind it, the hours the residents could work"
			+ "\nand worked, and what an hour is paid."),
]
const SINGLE_HEADERS: Array[String] = ["", "Met\n(%)", "", ""] # by TAB_
const COMBINED_TEXT := "Combined"
const COMBINED_TOOLTIP := ("\nAll types together; a need's satisfaction weighs each type's by what"
		+ "\nits want has cost over the last decade.")
const SATISFIER_HEADERS: Array[String] = ["Unmet\n(/d)", "Local\n($)"]
const SATISFIER_TOOLTIPS: Array[String] = [
	("What the facility's clear left unmet of what its users asked, row units per day:"
			+ "\nresidents and operations alike."),
	"The facility's local price, $ per row unit.",
]

const NO_VALUE := "—" ## Applies, but has no value now.
const NOT_APPLICABLE := "·" ## Doesn't apply to this type.
const WARNING_COLOR := Color(1.0, 0.75, 0.3)
const ALERT_COLOR := Color(1.0, 0.4, 0.4)
const BAR_COLOR := Color(0.62, 0.62, 0.62)
const SECTION_COLOR := Color(0.62, 0.62, 0.62)

const PERSIST_MODE := IVGlobal.PERSIST_PROCEDURAL  ## Save/load mode (procedural node).
## Member names persisted by save/load.
const PERSIST_PROPERTIES: Array[StringName] = [
	&"population_type",
	&"current_tab",
	&"_on_ready_tab",
]

# persisted
## The population type chosen, shown wherever it lives; -1 for all types together, or where
## only one lives, that one.
var population_type := -1
var current_tab: int = TAB_DEMOGRAPHY
var _on_ready_tab: int = TAB_DEMOGRAPHY

# not persisted
## Min width of each value column.
var column_width := 62.0
## Width of the bar left of the value columns.
var bar_width := 64.0
## Min width of the gutter right of the value columns.
var cell_gutter := 8.0
## Foldable title left-lead (fold-icon + style-box margin); aligns the header with line titles.
var foldable_indent := 20.0
## Trailing spacer on the out-of-scroll header; offsets its columns to match the in-scroll
## content past the vertical scrollbar.
var scroll_correction := 7.0

var _selection_manager: AstroSelectionManager
var _suppress_tab_listener := true

# table indexing
var _db_tables := IVTableData.db_tables
var _n_populations: int = IVTableData.table_n_rows[&"populations"]
var _n_needs: int = IVTableData.table_n_rows[&"needs"]
var _population_names: Array[StringName] = _db_tables[&"populations"][&"name"]
var _age_group_widths: Array[Array] = _db_tables[&"populations"][&"age_group_widths"]
var _first_adult_age_groups: PackedInt32Array = _db_tables[&"populations"][&"first_adult_age_group"]
var _first_elder_age_groups: PackedInt32Array = _db_tables[&"populations"][&"first_elder_age_group"]
var _starvation_thresholds: PackedFloat32Array = _db_tables[&"populations"][&"starvation_threshold"]
var _work_resources: Array[Array] = _db_tables[&"populations"][&"work_resources"] # its kinds
var _need_names: Array[StringName] = _db_tables[&"needs"][&"name"]
var _need_tiers: PackedInt64Array = _db_tables[&"needs"][&"tier"]
var _resource_names: Array[StringName] = _db_tables[&"resources"][&"name"]
var _quantity_kinds: PackedInt64Array = _db_tables[&"resources"][&"quantity_kind"]
# By [type * _n_needs + need]: whether the type has a want for the need, and the resources that
# fill its wants for it.
var _has_wants := PackedByteArray()
var _satisfiers: Array[PackedInt32Array] = []

# Blank icon used as the fold-arrow override for a line that doesn't unfold; keeps the title's
# left lead while hiding the (non-functional) arrow.
var _fold_icon_substitute := MeshTexture.new()

# built in code (see _build_ui)
var _tab_container: TabContainer
var _no_populations_label: Label
var _headers: Array[PopulationsHeaderRow] = []
var _content_vboxes: Array[VBoxContainer] = []

@warning_ignore("unsafe_property_access")
@onready var _memory: Dictionary = get_parent().memory # line open states


# ********************************** STATIC ***********************************

static func _make_cell_label() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = MOUSE_FILTER_PASS  # for its tooltip; clicks still reach a foldable
	return label


static func _apply_cells(labels: Array[Label], cells: PackedStringArray,
		tooltips: PackedStringArray, tones: PackedByteArray) -> void:
	for i in labels.size():
		var label := labels[i]
		if i >= cells.size():
			label.hide()
			continue
		label.show()
		label.text = cells[i]
		label.tooltip_text = tooltips[i]
		_apply_tone(label, tones[i])


static func _apply_tone(label: Label, tone: int) -> void:
	match tone:
		TONE_WARNING:
			label.add_theme_color_override(&"font_color", WARNING_COLOR)
		TONE_ALERT:
			label.add_theme_color_override(&"font_color", ALERT_COLOR)
		_:
			label.remove_theme_color_override(&"font_color")


static func _get_tone_color(tone: int) -> Color:
	match tone:
		TONE_WARNING:
			return WARNING_COLOR
		TONE_ALERT:
			return ALERT_COLOR
	return BAR_COLOR


# ************************* VIRTUAL & IMPLEMENTATION **************************

func _ready() -> void:
	IVStateManager.about_to_free_procedural_nodes.connect(_clear_procedural)
	visibility_changed.connect(_update_tab)
	_selection_manager = IVSelectionManager.get_selection_manager(self)
	_selection_manager.selection_changed.connect(_update_tab)
	_fold_icon_substitute.image_size.x = 16  # match the fold-arrow width
	_index_satisfiers()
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


## Refreshes the active populations tab. Wired to [InfoTabContainer]'s shared 1 s timer.
func timer_update() -> void:
	_update_tab()


func _index_satisfiers() -> void:
	var wants_table: Dictionary[StringName, Variant] = _db_tables[&"wants"]
	var want_populations: PackedInt32Array = wants_table[&"population"]
	var want_needs: PackedInt32Array = wants_table[&"need"]
	var want_inputs_column: Array[Array] = wants_table[&"in_inventory"]
	var want_inputs := Utils.to_array_of_packed_int32(want_inputs_column)
	_has_wants.resize(_n_populations * _n_needs)
	_satisfiers.resize(_n_populations * _n_needs)
	for want in want_populations.size():
		var index := want_populations[want] * _n_needs + want_needs[want]
		_has_wants[index] = 1
		var satisfiers := _satisfiers[index]
		for resource_type in want_inputs[want]:
			if !satisfiers.has(resource_type):
				satisfiers.append(resource_type)
		_satisfiers[index] = satisfiers


func _build_ui() -> void:
	_tab_container = TabContainer.new()
	_tab_container.size_flags_horizontal = SIZE_EXPAND_FILL
	_tab_container.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_tab_container)

	_no_populations_label = Label.new()
	_no_populations_label.text = "LABEL_NO_POPULATIONS"
	_no_populations_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_no_populations_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_no_populations_label.hide()
	add_child(_no_populations_label)

	var n_tabs := TAB_NAMES.size()
	_headers.resize(n_tabs)
	_content_vboxes.resize(n_tabs)
	for tab in n_tabs:
		var tab_vbox := VBoxContainer.new()
		tab_vbox.name = TAB_NAMES[tab]
		_tab_container.add_child(tab_vbox)

		var header := PopulationsHeaderRow.new(column_width, bar_width, cell_gutter,
				foldable_indent, scroll_correction)
		header.type_selected.connect(_select_type)
		tab_vbox.add_child(header)

		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tab_vbox.add_child(scroll)
		var content := VBoxContainer.new()
		content.size_flags_horizontal = SIZE_EXPAND_FILL
		content.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.add_child(content)

		_headers[tab] = header
		_content_vboxes[tab] = content

	_tab_container.tab_changed.connect(_select_tab)


func _select_tab(tab: int) -> void:
	if !_suppress_tab_listener:
		_on_ready_tab = tab
	current_tab = tab
	_update_tab()


func _select_type(type: int) -> void:
	population_type = type
	_update_tab()


func _update_tab(_dummy := false) -> void:
	if !visible or !IVStateManager.is_threads_allowed():
		return
	var target_name := _selection_manager.get_name()
	if !MainThreadGlobal.has_development(target_name):
		_update_no_populations()
		return
	MainThreadGlobal.call_proxy_thread(_get_proxy_data.bind(target_name, current_tab,
			population_type))


func _update_no_populations() -> void:
	_tab_container.hide()
	_no_populations_label.show()


# ******************************* PROXY THREAD ********************************

func _get_proxy_data(target_name: StringName, tab: int, chosen_type: int) -> void:
	var proxy := Proxy.get_proxy_by_name(target_name)
	if proxy:
		var locus := proxy as LocusProxy
		if locus and locus.facilities.size() == 1:
			proxy = locus.facilities[0]
	if !proxy or !proxy.has_development():
		_update_no_populations.call_deferred()
		return
	var data := PopulationsData.new()
	for type in _n_populations:
		if proxy.get_population_number(type) > 0.0:
			data.types.append(type)
	if data.types.is_empty():
		_update_no_populations.call_deferred()
		return
	data.types.sort_custom(func(a: int, b: int) -> bool:
		return proxy.get_population_number(a) > proxy.get_population_number(b))
	var facility := proxy as FacilityProxy
	data.at_facility = facility != null
	if data.types.has(chosen_type) or data.types.size() == 1:
		var shown_type := chosen_type if data.types.has(chosen_type) else data.types[0]
		data.columns.append(_get_column(proxy, shown_type, data.types))
		if tab == TAB_NEEDS and facility:
			_get_satisfier_values(facility, shown_type, data)
	else:
		for type: int in data.types.slice(0, MAX_TYPE_COLUMNS):
			data.columns.append(_get_column(proxy, type, data.types))
		data.columns.append(_get_column(proxy, -1, data.types))
	_update_tab_display.call_deferred(tab, data)


# A column for [param type], or for all [param types] if -1.
func _get_column(proxy: Proxy, type: int, types: Array[int]) -> ColumnData:
	var column := ColumnData.new()
	column.population_type = type
	column.number = proxy.get_population_number(type)
	for stage in Enums.LifeStages.size():
		column.stage_numbers.append(proxy.get_population_stage_number(type, stage))
	if type != -1:
		for age_group in _age_group_widths[type].size() + 1:
			column.age_group_numbers.append(proxy.get_population_age_group_number(type, age_group))
	column.birth_rate = proxy.get_population_birth_rate(type)
	column.death_rate = proxy.get_population_death_rate(type)
	column.starvation_rate = proxy.get_population_starvation_rate(type)
	column.arrival_rate = proxy.get_population_arrival_rate(type)
	column.departure_rate = proxy.get_population_departure_rate(type)
	column.life_expectancy = proxy.get_population_life_expectancy(type) if type != -1 else NAN
	column.satisfactions.resize(_n_needs)
	for need in _n_needs:
		column.satisfactions[need] = (proxy.get_population_satisfaction(type, need)
				if _has_want(type, types, need) else NAN)
	column.wealth = proxy.get_population_wealth(type)
	column.years_of_wants = proxy.get_population_years_of_wants(type)
	column.inequality = proxy.get_population_inequality(type)
	column.participation = proxy.get_population_participation(type)
	column.offered_hours = proxy.get_population_offered_hours(type)
	column.worked_hours = proxy.get_population_worked_hours(type)
	column.wage = proxy.get_population_wage(type)
	column.productivity = proxy.get_population_productivity(type)
	if type != -1:
		column.schooling = proxy.get_population_schooling(type)
		column.expected_schooling = proxy.get_population_expected_schooling(type)
		for age_group in _age_group_widths[type].size() + 1:
			column.age_group_schoolings.append(proxy.get_population_schooling(type, age_group))
	var facility := proxy as FacilityProxy
	var work_resource := _get_work_resource(type, types)
	column.work_price = (facility.get_inventory_local_price(work_resource)
			if facility and work_resource != -1 else NAN)
	if facility:
		for each_type: int in ([type] if type != -1 else types):
			var kinds: Array = _work_resources[each_type]
			for kind in kinds.size():
				var resource_type: int = kinds[kind]
				column.kind_prices[resource_type] = facility.get_inventory_local_price(
						resource_type)
				if type != -1:
					column.kind_shares[resource_type] = facility.get_population_work_share(type,
							kind)
					column.kind_productivities[resource_type] = (
							facility.get_population_work_productivity(type, kind))
		# Where the type works several kinds, its work's price is theirs at its shares; a kind it
		# works none of may have no price.
		if type != -1 and _work_resources[type].size() > 1:
			column.work_price = 0.0
			for resource_type: int in column.kind_shares:
				var share := column.kind_shares[resource_type]
				if share > 0.0:
					column.work_price += share * column.kind_prices[resource_type]
	column.spending = proxy.get_population_spending(type)
	column.dividends = proxy.get_population_dividends(type)
	column.price_level = proxy.get_population_price_level(type)
	return column


func _get_satisfier_values(facility: FacilityProxy, type: int, data: PopulationsData) -> void:
	for need in _n_needs:
		for resource_type in _satisfiers[type * _n_needs + need]:
			data.unmet_rates[resource_type] = facility.get_inventory_unmet_rate(resource_type)
			data.local_prices[resource_type] = facility.get_inventory_local_price(resource_type)


# ******************************** MAIN THREAD ********************************

func _update_tab_display(tab: int, data: PopulationsData) -> void:
	_no_populations_label.hide()
	_tab_container.show()
	var is_single := data.columns.size() == 1
	var headers := PackedStringArray()
	var tooltips := PackedStringArray()
	for column in data.columns:
		var type := column.population_type
		if is_single:
			headers.append(SINGLE_HEADERS[tab])
			tooltips.append(TYPE_COLUMN_TOOLTIPS[tab])
			continue
		headers.append(_get_type_header(type))
		tooltips.append(_get_type_text(type) + "\n" + TYPE_COLUMN_TOOLTIPS[tab]
				+ (COMBINED_TOOLTIP if type == -1 else ""))
	if tab == TAB_NEEDS and is_single and data.at_facility:
		headers.append_array(SATISFIER_HEADERS)
		tooltips.append_array(SATISFIER_TOOLTIPS)
	var lines: Array[LineData]
	match tab:
		TAB_DEMOGRAPHY:
			lines = _get_demography_lines(data)
		TAB_NEEDS:
			lines = _get_needs_lines(data)
		TAB_MEANS:
			lines = _get_means_lines(data)
		_:
			lines = _get_work_lines(data)
	var is_bar_shown := is_single and (tab == TAB_DEMOGRAPHY or tab == TAB_NEEDS)
	var type_ids: Array[int] = data.types.duplicate()
	if data.types.size() > 1:
		type_ids.append(-1)
	var type_texts := PackedStringArray()
	for type in type_ids:
		type_texts.append(_get_type_text(type))
	var shown_type := data.columns[0].population_type if is_single else -1
	_headers[tab].set_header(type_ids, type_texts, shown_type, headers, tooltips,
			is_bar_shown)

	var content := _content_vboxes[tab]
	var n_lines := lines.size()
	var n_children := content.get_child_count()
	while n_children < n_lines:
		content.add_child(PopulationsLine.new(_memory, column_width, bar_width, cell_gutter,
				_fold_icon_substitute))
		n_children += 1
	for i in n_lines:
		var line: PopulationsLine = content.get_child(i)
		line.set_line(lines[i], is_bar_shown)
		line.show()
	for i in range(n_lines, n_children):
		var unused_line: Control = content.get_child(i)
		unused_line.hide()


func _get_demography_lines(data: PopulationsData) -> Array[LineData]:
	const YEAR := IVUnits.YEAR
	var columns := data.columns
	var is_single := columns.size() == 1
	var lines: Array[LineData] = []
	var heads := _make_line("Heads")
	for column in columns:
		_add_cell(heads, IVQFormat.metric_number(column.number), _format_named(column.number))
	lines.append(heads)
	for stage in Enums.LifeStages.size():
		var line := _make_line(STAGE_TEXTS[stage] + " (%)")
		for column in columns:
			var stage_number := column.stage_numbers[stage]
			_add_cell(line, _format_share(_get_ratio(stage_number, column.number)),
					_format_named(stage_number) + " heads")
		if is_single:
			_add_age_groups(line, columns[0], stage)
		lines.append(line)
	var births := _make_line("Births (/k·y)",
			"Births a year per thousand heads, over about a quarter.")
	var deaths := _make_line("Deaths (/k·y)",
			"Deaths a year per thousand heads, starvation's included, over about a quarter.")
	var starvation := _make_line("Starvation (/k·y)",
			"Deaths a year per thousand heads for want of life support, over about a quarter.")
	var increase := _make_line("Natural increase (%/y)",
			"Births less deaths, a percent of the heads a year.")
	var arrivals := _make_line("Arrivals (/k·y)",
			"Movers who came from elsewhere at their locus, a year per thousand heads, over about a"
			+ " quarter.\nAt a locus or a player, its places' movers to one another count too.")
	var departures := _make_line("Departures (/k·y)",
			"Movers who left for elsewhere at their locus, a year per thousand heads, over about a"
			+ " quarter.")
	var expectancy := _make_line("Life expectancy (y)",
			"The mean lifetime of a newborn at the present death rates, a type's own.\n"
			+ "Unknown where one of its age groups is empty.")
	for column in columns:
		var per_thousand := _get_ratio(1000.0 * YEAR, column.number)
		_add_cell(births, _format_value(column.birth_rate * per_thousand))
		_add_cell(deaths, _format_value(column.death_rate * per_thousand))
		var starvation_rate := column.starvation_rate * per_thousand
		_add_cell(starvation, _format_value(starvation_rate), "",
				TONE_ALERT if starvation_rate > 0.0 else TONE_NORMAL)
		_add_cell(increase, _format_value((column.birth_rate - column.death_rate)
				* per_thousand / 10.0, true))
		_add_cell(arrivals, _format_value(column.arrival_rate * per_thousand))
		_add_cell(departures, _format_value(column.departure_rate * per_thousand))
		_add_cell(expectancy, NOT_APPLICABLE if column.population_type == -1
				else _format_value(column.life_expectancy / YEAR))
	lines.append_array([births, deaths, starvation, increase, arrivals, departures, expectancy])
	return lines


func _get_needs_lines(data: PopulationsData) -> Array[LineData]:
	var columns := data.columns
	var is_single := columns.size() == 1
	var is_satisfiers_shown := is_single and data.at_facility
	var lines: Array[LineData] = []
	for tier in TIER_TEXTS.size():
		var section := _make_line(TIER_TEXTS[tier], TIER_TOOLTIPS[tier])
		section.heading = true
		lines.append(section)
		for need in _n_needs:
			if _need_tiers[need] != tier:
				continue
			var line := _make_line(tr(_need_names[need]))
			for column in columns:
				var satisfaction := column.satisfactions[need]
				if is_nan(satisfaction):
					_add_cell(line, NOT_APPLICABLE, "No want for it.")
					continue
				var tone := _get_satisfaction_tone(column.population_type, data.types, need,
						satisfaction)
				_add_cell(line, _format_percent(satisfaction), "", tone)
				if is_single:
					line.share = satisfaction
					line.bar_tone = tone
			if !is_satisfiers_shown:
				lines.append(line)
				continue
			_add_cell(line, "")
			_add_cell(line, "")
			var type := columns[0].population_type
			if !is_nan(columns[0].satisfactions[need]):
				line.memory_key = "POP_" + _need_names[need]
				for resource_type in _satisfiers[type * _n_needs + need]:
					line.rows.append(_make_satisfier_row(resource_type, data))
			lines.append(line)
	return lines


func _get_means_lines(data: PopulationsData) -> Array[LineData]:
	var columns := data.columns
	var lines: Array[LineData] = []
	var wealth := _make_line("Wealth ($)")
	var wealth_per_head := _make_line("Wealth a head ($)")
	var years := _make_line("Years of wants (y)",
			"What the wealth buys: the years of the wants it would pay for at local prices.\n"
			+ "It compares across places, as purchasing-power parity does.")
	var inequality := _make_line("Inequality",
			"How unevenly the residents hold their wealth in years of their wants, as a Gini\n"
			+ "coefficient: 0 where all hold alike, toward 1 where a few hold most of it. Over\n"
			+ "several places or types it counts how far their means differ as well.")
	var price_level := _make_line("Price level",
			"What a year of the residents' wants costs at local prices over what it has cost\n"
			+ "over the last decade.")
	var pay := _make_line("Pay ($/d)",
			"What the residents' work was paid in their last interval, a day.")
	var spent := _make_line("Spent ($/d)",
			"What the residents paid for what they drew in their last interval, a day.")
	var dividends := _make_line("Dividends ($/d)",
			"What their facility paid the residents as its owners in its last interval, a day,\n"
			+ "less what it drew from them where it was short. The residents own their polity's\n"
			+ "facilities, its public share through its treasury.")
	for column in columns:
		_add_cell(wealth, _format_money(column.wealth),
				"$" + _format_named(column.wealth / IVUnits.USD))
		_add_cell(wealth_per_head, _format_money(_get_ratio(column.wealth, column.number)))
		_add_cell(years, _format_value(column.years_of_wants)
				if _has_any_want(column.population_type, data.types) else NOT_APPLICABLE)
		_add_cell(inequality, _format_gini(column.inequality)
				if _has_any_want(column.population_type, data.types) else NOT_APPLICABLE)
		_add_cell(price_level, _format_value(column.price_level))
		var paid := column.wage * column.worked_hours if column.worked_hours > 0.0 else 0.0
		_add_cell(pay, _format_money(paid * IVUnits.DAY))
		_add_cell(spent, _format_money(column.spending * IVUnits.DAY))
		_add_cell(dividends, _format_money(column.dividends * IVUnits.DAY))
	lines.append_array([wealth, wealth_per_head, years, inequality, price_level, pay, spent,
			dividends])
	return lines


func _get_work_lines(data: PopulationsData) -> Array[LineData]:
	var columns := data.columns
	var lines: Array[LineData] = []
	var unit := _get_work_unit(_get_work_resource(-1, data.types))
	var productivity := _make_line("Productivity",
			"The work an hour of the residents makes, at their kinds of work at their shares of\n"
			+ "the hours: 1 is an hour with the reference schooling, the USA's of 2015, what the\n"
			+ "recipes assume, which each operation draws at its owner's technology. Over several\n"
			+ "places or types, the work their hours made over those hours.")
	var schooling := _make_line("Schooling (y)",
			"The years of school the residents' workforce holds, each life stage weighted as it\n"
			+ "works; each year past the reference makes an hour more productive, as far as each\n"
			+ "kind of work uses it. By age group, the young count what they will hold as they\n"
			+ "leave theirs.")
	var expected := _make_line("Expected schooling (y)",
			"The years of school a newborn would gain at the learning the young were served in\n"
			+ "their last interval.")
	var participation := _make_line("Participation (%)",
			"The most of their able hours the residents offer.")
	var offered := _make_line("Able (%s/d)" % unit,
			"The hours the residents could work in their last interval, a day: their able hours at\n"
			+ "their participation, less those their people lent as staff work elsewhere.")
	var unemployment := _make_line("Not worked (%)",
			"The share of the hours the residents could work that they didn't in the last interval:\n"
			+ "those they kept, worth more to them than what the wage brought, and those the\n"
			+ "facility's work didn't draw at the wage.")
	var wage := _make_line("Wage ($/%s)" % unit,
			"What an hour of the residents' work was paid in their last interval: the price of\n"
			+ "work times their productivity and the share of it their facility pays.")
	var work_price := _make_line("Price of work ($/%s)" % unit,
			"The local price of work, an hour at productivity 1, in the residents' last interval;\n"
			+ "where they work several kinds, the kinds' at the shares of their hours.")
	var paid_share := _make_line("Paid of its price (%)",
			"The share of the price of their work the residents were paid in their last interval:\n"
			+ "all of it while their facility can still borrow, and less once it owes all its own\n"
			+ "income carries, so that it pays out what it takes in.")
	for column in columns:
		var work_resource := _get_work_resource(column.population_type, data.types)
		var multiplier := (_get_unit_multiplier(work_resource, NAN) if work_resource != -1
				else IVUnits.HOUR)
		_add_cell(productivity, _format_productivity(column.productivity))
		if column.population_type == -1:
			_add_cell(schooling, NOT_APPLICABLE)
			_add_cell(expected, NOT_APPLICABLE)
		else:
			_add_cell(schooling, _format_schooling(column.schooling))
			_add_cell(expected, _format_schooling(column.expected_schooling))
		_add_cell(participation, _format_percent(column.participation))
		_add_cell(offered, IVQFormat.metric_number(column.offered_hours * IVUnits.DAY / multiplier))
		var worked_share := _get_ratio(column.worked_hours, column.offered_hours)
		_add_cell(unemployment, _format_percent(1.0 - worked_share))
		_add_cell(wage, _format_price(column.wage * multiplier))
		if !data.at_facility:
			_add_cell(work_price, NOT_APPLICABLE)
			_add_cell(paid_share, NOT_APPLICABLE)
			continue
		_add_cell(work_price, _format_price(column.work_price * multiplier))
		_add_cell(paid_share, _format_percent(_get_ratio(column.wage,
				column.work_price * column.productivity)))
	if columns.size() == 1 and columns[0].population_type != -1:
		_add_age_group_schoolings(schooling, columns[0])
	lines.append_array([productivity, schooling, expected, participation, offered,
			unemployment, wage, work_price, paid_share])
	lines.append_array(_get_kind_lines(data))
	return lines


# A share, a productivity and a price line for each kind of work some type here works among
# others.
func _get_kind_lines(data: PopulationsData) -> Array[LineData]:
	var lines: Array[LineData] = []
	var kinds: Array[int] = []
	for type in data.types:
		var type_kinds: Array = _work_resources[type]
		if type_kinds.size() < 2:
			continue
		for resource_type: int in type_kinds:
			if !kinds.has(resource_type):
				kinds.append(resource_type)
	for resource_type in kinds:
		var kind_name := tr(_resource_names[resource_type])
		var multiplier := _get_unit_multiplier(resource_type, NAN)
		var share := _make_line("%s (%% of hours)" % kind_name,
				"The share of the residents' hours in this kind of work, which moves toward the\n"
				+ "kinds that pay better an hour over years, as people change trades.")
		var productivity := _make_line("Productivity at %s" % kind_name,
				"The work an hour of the residents makes at this kind: 1.0 is the hour its\n"
				+ "recipes assume. Each kind gains from each level of school as it uses it.")
		var price := _make_line("Price of %s ($/%s)" % [kind_name, _get_work_unit(resource_type)],
				"The local price of this kind of work, an hour at productivity 1, in the\n"
				+ "residents' last interval.")
		for column in data.columns:
			if !data.at_facility:
				_add_cell(share, NOT_APPLICABLE)
				_add_cell(productivity, NOT_APPLICABLE)
				_add_cell(price, NOT_APPLICABLE)
				continue
			_add_cell(share, _format_percent(column.kind_shares[resource_type])
					if column.kind_shares.has(resource_type) else NOT_APPLICABLE)
			_add_cell(productivity, _format_productivity(column.kind_productivities[resource_type])
					if column.kind_productivities.has(resource_type) else NOT_APPLICABLE)
			_add_cell(price, _format_price(column.kind_prices[resource_type] * multiplier
					if column.kind_prices.has(resource_type) else NAN))
		lines.append_array([share, productivity, price])
	return lines


func _make_line(title: String, title_tooltip := "") -> LineData:
	var line := LineData.new()
	line.title = title
	line.title_tooltip = title_tooltip
	return line


func _add_cell(line: LineData, text: String, tooltip := "", tone: int = TONE_NORMAL) -> void:
	line.cells.append(text)
	line.tooltips.append(tooltip)
	line.tones.append(tone)


# Makes [param line], life [param stage]'s share of [param column], unfold to its age groups'.
func _add_age_groups(line: LineData, column: ColumnData, stage: int) -> void:
	var type := column.population_type
	line.memory_key = "POP_STAGE_%d" % stage
	line.share = _get_ratio(column.stage_numbers[stage], column.number)
	var first_age_group := 0
	var end_age_group := _first_adult_age_groups[type]
	if stage == Enums.LifeStages.LIFE_STAGE_ADULT:
		first_age_group = end_age_group
		end_age_group = _first_elder_age_groups[type]
	elif stage == Enums.LifeStages.LIFE_STAGE_ELDER:
		first_age_group = _first_elder_age_groups[type]
		end_age_group = column.age_group_numbers.size()
	var age_group_texts := _get_age_group_texts(type)
	for age_group in range(first_age_group, end_age_group):
		var age_group_number := column.age_group_numbers[age_group]
		var age_group_share := _get_ratio(age_group_number, column.number)
		var row := _make_line(age_group_texts[age_group])
		_add_cell(row, _format_share(age_group_share), _format_named(age_group_number) + " heads")
		row.share = age_group_share
		line.rows.append(row)


# Makes [param line], the workforce's schooling, unfold to each age group's of [param column].
func _add_age_group_schoolings(line: LineData, column: ColumnData) -> void:
	line.memory_key = "POP_SCHOOLING"
	var age_group_texts := _get_age_group_texts(column.population_type)
	for age_group in column.age_group_schoolings.size():
		var row := _make_line(age_group_texts[age_group])
		_add_cell(row, _format_schooling(column.age_group_schoolings[age_group]),
				_format_named(column.age_group_numbers[age_group]) + " heads")
		line.rows.append(row)


func _make_satisfier_row(resource_type: int, data: PopulationsData) -> LineData:
	var unmet_rate: float = data.unmet_rates.get(resource_type, 0.0)
	var local_price: float = data.local_prices.get(resource_type, NAN)
	var multiplier := _get_unit_multiplier(resource_type, local_price)
	var row := _make_line(_get_resource_title(resource_type, local_price))
	_add_cell(row, "")
	_add_cell(row, _format_rate(unmet_rate, multiplier), "",
			TONE_WARNING if unmet_rate > 0.0 else TONE_NORMAL)
	_add_cell(row, _format_price(local_price * multiplier))
	return row


# True if [param type], or any of [param types] if -1, has a want for [param need].
func _has_want(type: int, types: Array[int], need: int) -> bool:
	if type != -1:
		return _has_wants[type * _n_needs + need] == 1
	for each_type in types:
		if _has_wants[each_type * _n_needs + need]:
			return true
	return false


func _has_any_want(type: int, types: Array[int]) -> bool:
	for need in _n_needs:
		if _has_want(type, types, need):
			return true
	return false


# An existence need below its type's starvation threshold kills; any shortfall in one shows. All
# types together take the highest threshold among [param types].
func _get_satisfaction_tone(type: int, types: Array[int], need: int, satisfaction: float
		) -> int:
	if _need_tiers[need] != Enums.NeedTiers.NEED_TIER_EXISTENCE:
		return TONE_NORMAL
	var threshold := 0.0
	for each_type in types:
		if (type == -1 or each_type == type) and _has_wants[each_type * _n_needs + need]:
			threshold = maxf(threshold, _starvation_thresholds[each_type])
	if satisfaction < threshold:
		return TONE_ALERT
	if roundi(satisfaction * 100.0) < 100:
		return TONE_WARNING
	return TONE_NORMAL


# The first kind of work of [param type], or of the first of [param types] that makes one if -1;
# -1 if none does.
func _get_work_resource(type: int, types: Array[int]) -> int:
	for each_type: int in ([type] if type != -1 else types):
		var kinds: Array = _work_resources[each_type]
		if kinds:
			return kinds[0]
	return -1


func _get_work_unit(work_resource: int) -> String:
	return _get_unit_symbol(work_resource, NAN) if work_resource != -1 else "h"


# Sim units in the unit [param resource_type] reads in at [param price] ([ResourceUnits]).
func _get_unit_multiplier(resource_type: int, price: float) -> float:
	var kind := _quantity_kinds[resource_type]
	return ResourceUnits.get_multiplier(kind, ResourceUnits.get_step(kind, price))


func _get_unit_symbol(resource_type: int, price: float) -> String:
	var kind := _quantity_kinds[resource_type]
	return ResourceUnits.get_symbol(kind, ResourceUnits.get_step(kind, price))


# Each age group's bounds in years, the last open-ended.
func _get_age_group_texts(type: int) -> PackedStringArray:
	var widths: Array = _age_group_widths[type]
	var texts := PackedStringArray()
	var start := 0.0
	for width: float in widths:
		var end := start + width / IVUnits.YEAR
		texts.append("%s–%s y" % [_format_years(start), _format_years(end)])
		start = end
	texts.append("%s+ y" % _format_years(start))
	return texts


func _get_type_header(type: int) -> String:
	return _get_type_text(type).replace(" ", "\n")


func _get_type_text(type: int) -> String:
	return COMBINED_TEXT if type == -1 else tr(_population_names[type])


func _get_resource_title(resource_type: int, price: float) -> String:
	var title := tr(_resource_names[resource_type])
	var symbol := _get_unit_symbol(resource_type, price)
	return "%s (%s)" % [title, symbol] if symbol else title


func _get_ratio(numerator: float, denominator: float) -> float:
	return numerator / denominator if denominator > 0.0 else NAN


# Formats [param money] in dollars.
func _format_money(money: float) -> String:
	if is_nan(money):
		return NO_VALUE
	if !money:
		return "0"
	return IVQFormat.metric_number(money / IVUnits.USD)


func _format_named(number: float) -> String:
	if is_nan(number):
		return NO_VALUE
	return IVQFormat.named_number(number, 3, IVQFormat.TextFormat.SHORT_LOWER_CASE, true,
			999.5)


func _format_value(value: float, is_signed := false) -> String:
	if is_nan(value) or is_inf(value):
		return NO_VALUE
	if !value:
		return "0"
	var text := IVQFormat.metric_number(value)
	return "+" + text if is_signed and value > 0.0 else text


func _format_years(years: float) -> String:
	if is_equal_approx(years, roundf(years)):
		return str(roundi(years))
	return "%.1f" % years


func _format_share(share: float) -> String:
	return _format_value(share * 100.0)


func _format_percent(share: float) -> String:
	if is_nan(share):
		return NO_VALUE
	return "%.f" % (share * 100.0)


func _format_productivity(productivity: float) -> String:
	if is_nan(productivity):
		return NO_VALUE
	return "%.2f" % productivity


# Formats [param schooling], a time, in years.
func _format_schooling(schooling: float) -> String:
	if is_nan(schooling):
		return NO_VALUE
	return "%.1f" % (schooling / IVUnits.YEAR)


# Formats [param inequality], the standard deviation of the log of a lognormal, as its Gini
# coefficient, erf(inequality / 2).
func _format_gini(inequality: float) -> String:
	if is_nan(inequality):
		return NO_VALUE
	return "%.2f" % Utils.get_gini(inequality)


# Formats [param price], money per row unit, in dollars.
func _format_price(price: float) -> String:
	if !(price > 0.0):
		return NO_VALUE
	return IVQFormat.metric_number(price / IVUnits.USD)


# Formats [param rate], in sim units per second, as row units of [param multiplier] sim units per
# day.
func _format_rate(rate: float, multiplier: float) -> String:
	if !rate:
		return "0"
	return IVQFormat.metric_number(rate * IVUnits.DAY / multiplier)


# ****************************** INNER CLASSES ********************************
# Columns are right-anchored, as in itab_markets.gd: a line is a full-width foldable whose
# title is the native title and whose bar and value cells are a right-aligned title control;
# its rows and the out-of-scroll header end at the same right edge, the header past the vertical
# scrollbar by a trailing spacer.

class PopulationsData extends RefCounted:
	# What the selection shows, gathered on the proxy thread. Rates are sim units per second,
	# prices sim units.
	var at_facility := false
	var types: Array[int] = [] # present, most populous first
	var columns: Array[ColumnData] = []
	var unmet_rates: Dictionary[int, float] = {} # by satisfier resource
	var local_prices: Dictionary[int, float] = {} # by satisfier resource


class ColumnData extends RefCounted:
	# One population type's values, or all types' for population_type -1.
	var population_type: int
	var number: float
	var stage_numbers := PackedFloat64Array() # by Enums.LifeStages
	var age_group_numbers := PackedFloat64Array()
	var birth_rate: float
	var death_rate: float
	var starvation_rate: float
	var arrival_rate: float
	var departure_rate: float
	var life_expectancy: float
	var satisfactions := PackedFloat64Array() # by need; NAN where the type has no want for it
	var wealth: float
	var years_of_wants: float
	var inequality: float # the standard deviation of the log of the means
	var participation: float
	var offered_hours: float
	var worked_hours: float
	var wage: float # per hour worked, the work resource's sim unit; NAN where no one worked
	var productivity: float # the work an hour makes; NAN where no one worked away from a facility
	var schooling := NAN # the workforce's, in seconds; NAN for all types
	var expected_schooling := NAN # a newborn's at the young's learning, in seconds
	var age_group_schoolings := PackedFloat64Array() # in seconds; empty for all types
	var work_price: float # the local price of its work at a facility; NAN elsewhere or none
	var kind_shares: Dictionary[int, float] = {} # by kind; of its hours, at a facility, one type
	var kind_productivities: Dictionary[int, float] = {} # by kind; an hour's work, as kind_shares
	var kind_prices: Dictionary[int, float] = {} # by kind; its local price, at a facility; NAN: none
	var spending: float # dollars a second
	var dividends: float # dollars a second, less what was drawn
	var price_level: float # of the residents' wants; NAN where nothing is wanted


class LineData extends RefCounted:
	# One line of a view, formatted on the main thread.
	var title: String
	var title_tooltip := ""
	var memory_key := "" # "" for a line that doesn't unfold
	var heading := false
	var share := NAN # the bar's fill; NAN shows none
	var bar_tone: int = TONE_NORMAL
	var cells := PackedStringArray()
	var tooltips := PackedStringArray()
	var tones := PackedByteArray()
	var rows: Array[LineData] = [] # what the line unfolds to


class PopulationsHeaderRow extends HBoxContainer:
	# The type picker fills the left; the column headers sit over the value cells.

	signal type_selected(type: int)

	var _indent_spacer := Control.new()
	var _type_button := OptionButton.new()
	var _fill_spacer := Control.new()
	var _bar_spacer := Control.new()
	var _cells: Array[Label] = []
	var _trailing_spacer := Control.new()
	var _types: Array[int] = []
	var _column_width: float
	var _bar_width: float
	var _cell_gutter: float
	var _foldable_indent: float
	var _scroll_correction: float


	func _init(column_width: float, bar_width: float, cell_gutter: float, foldable_indent: float,
			scroll_correction: float) -> void:
		_column_width = column_width
		_bar_width = bar_width
		_cell_gutter = cell_gutter
		_foldable_indent = foldable_indent
		_scroll_correction = scroll_correction
		size_flags_horizontal = SIZE_FILL
		add_theme_constant_override(&"separation", 0)  # explicit gutters/widths only
		add_child(_indent_spacer)
		_type_button.size_flags_vertical = SIZE_SHRINK_CENTER
		_type_button.tooltip_text = "The population type shown"
		_type_button.item_selected.connect(_on_item_selected)
		add_child(_type_button)
		_fill_spacer.size_flags_horizontal = SIZE_EXPAND_FILL
		add_child(_fill_spacer)
		add_child(_bar_spacer)
		_cells.resize(N_CELLS)
		for i in N_CELLS:
			var cell := ITabPopulations._make_cell_label()
			cell.clip_text = false
			cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			add_child(cell)
			_cells[i] = cell
		add_child(_trailing_spacer)
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_header(types: Array[int], type_texts: PackedStringArray, shown_type: int,
			headers: PackedStringArray, tooltips: PackedStringArray, is_bar_shown: bool) -> void:
		if types != _types:
			_types = types.duplicate()
			_type_button.clear()
			for type_text in type_texts:
				_type_button.add_item(type_text)
		_type_button.select(_types.find(shown_type))
		_bar_spacer.visible = is_bar_shown
		var tones := PackedByteArray()
		tones.resize(headers.size())
		ITabPopulations._apply_cells(_cells, headers, tooltips, tones)


	func _on_item_selected(index: int) -> void:
		type_selected.emit(_types[index])


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		_indent_spacer.custom_minimum_size.x = _foldable_indent * multiplier
		_bar_spacer.custom_minimum_size.x = _bar_width * multiplier
		_trailing_spacer.custom_minimum_size.x = (_cell_gutter + _scroll_correction) * multiplier
		var cell_width := _column_width * multiplier
		for cell in _cells:
			cell.custom_minimum_size.x = cell_width


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)


class PopulationsLine extends FoldableContainer:
	# One line: the native title shows its name, a right-aligned title control its bar and
	# cells, and it unfolds to its rows. One with no rows gets a blank fold-icon substitute and
	# can't be unfolded.

	var _rows_vbox := VBoxContainer.new()
	var _bar: PopulationsBar
	var _cells: Array[Label] = []
	var _gutter := Control.new()
	var _memory: Dictionary
	var _fold_icon_substitute: Texture2D
	var _column_width: float
	var _bar_width: float
	var _cell_gutter: float
	var _memory_key: String
	var _singular: bool


	func _init(memory: Dictionary, column_width: float, bar_width: float, cell_gutter: float,
			fold_icon_substitute: Texture2D) -> void:
		_memory = memory
		_column_width = column_width
		_bar_width = bar_width
		_cell_gutter = cell_gutter
		_fold_icon_substitute = fold_icon_substitute
		size_flags_horizontal = SIZE_FILL  # full width; cells right-align to the content edge
		var block := HBoxContainer.new()
		block.add_theme_constant_override(&"separation", 0)  # explicit gutters/widths only
		_bar = PopulationsBar.new(bar_width)
		block.add_child(_bar)
		_cells.resize(N_CELLS)
		for i in N_CELLS:
			var cell := ITabPopulations._make_cell_label()
			block.add_child(cell)
			_cells[i] = cell
		block.add_child(_gutter)
		add_title_bar_control(block)
		add_child(_rows_vbox)
		folding_changed.connect(_on_folding_changed)
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_line(line: LineData, is_bar_shown: bool) -> void:
		title = line.title
		tooltip_text = line.title_tooltip
		if line.heading:
			add_theme_color_override(&"font_color", SECTION_COLOR)
			add_theme_color_override(&"collapsed_font_color", SECTION_COLOR)
		else:
			remove_theme_color_override(&"font_color")
			remove_theme_color_override(&"collapsed_font_color")
		_bar.visible = is_bar_shown
		_bar.set_share(line.share, line.bar_tone)
		ITabPopulations._apply_cells(_cells, line.cells, line.tooltips, line.tones)
		_memory_key = line.memory_key
		if line.rows.is_empty():
			add_theme_icon_override(&"folded_arrow", _fold_icon_substitute)
			_singular = true
			folded = true
		else:
			remove_theme_icon_override(&"folded_arrow")
			_singular = false
			folded = _memory.get(_memory_key, true)  # start closed

		var n_rows := line.rows.size()
		var n_children := _rows_vbox.get_child_count()
		while n_children < n_rows:
			_rows_vbox.add_child(PopulationsRow.new(_column_width, _bar_width, _cell_gutter,
					SUBGROUP_INDENT))
			n_children += 1
		for i in n_rows:
			var row: PopulationsRow = _rows_vbox.get_child(i)
			row.set_row(line.rows[i], is_bar_shown)
			row.show()
		for i in range(n_rows, n_children):
			var unused_row: Control = _rows_vbox.get_child(i)
			unused_row.hide()


	func _on_folding_changed(is_folded_: bool) -> void:
		if !_singular:
			_memory[_memory_key] = is_folded_
			return
		if !is_folded_:  # a line with no rows can't be unfolded
			fold()


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		_gutter.custom_minimum_size.x = _cell_gutter * multiplier
		var cell_width := _column_width * multiplier
		for cell in _cells:
			cell.custom_minimum_size.x = cell_width


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)


class PopulationsRow extends HBoxContainer:
	# One row a line unfolds to. The name fills the left; the bar and cells hug the right so
	# they line up with the line's right-aligned title control.

	var _indent_spacer := Control.new()
	var _name_label := Label.new()
	var _bar: PopulationsBar
	var _cells: Array[Label] = []
	var _gutter := Control.new()
	var _column_width: float
	var _cell_gutter: float
	var _indent: float


	func _init(column_width: float, bar_width: float, cell_gutter: float, indent: float) -> void:
		_column_width = column_width
		_cell_gutter = cell_gutter
		_indent = indent
		size_flags_horizontal = SIZE_FILL
		add_theme_constant_override(&"separation", 0)  # explicit gutters/widths only
		add_child(_indent_spacer)
		_name_label.clip_text = true
		_name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		add_child(_name_label)
		_bar = PopulationsBar.new(bar_width)
		add_child(_bar)
		_cells.resize(N_CELLS)
		for i in N_CELLS:
			var cell := ITabPopulations._make_cell_label()
			add_child(cell)
			_cells[i] = cell
		add_child(_gutter)
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_row(line: LineData, is_bar_shown: bool) -> void:
		_name_label.text = line.title
		_bar.visible = is_bar_shown
		_bar.set_share(line.share, line.bar_tone)
		ITabPopulations._apply_cells(_cells, line.cells, line.tooltips, line.tones)


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		_indent_spacer.custom_minimum_size.x = _indent * multiplier
		_gutter.custom_minimum_size.x = _cell_gutter * multiplier
		var cell_width := _column_width * multiplier
		for cell in _cells:
			cell.custom_minimum_size.x = cell_width


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)


class PopulationsBar extends Control:
	# A share as a horizontal bar, from empty to the full width at 1.0.

	var _fill := ColorRect.new()
	var _bar_width: float


	func _init(bar_width: float) -> void:
		_bar_width = bar_width
		mouse_filter = MOUSE_FILTER_IGNORE
		_fill.mouse_filter = MOUSE_FILTER_IGNORE
		_fill.anchor_top = 0.3
		_fill.anchor_bottom = 0.7
		_fill.anchor_left = 0.05
		add_child(_fill)
		var gui_size: int = IVSettingsManager.get_setting(&"gui_size")
		_resize(gui_size)
		IVSettingsManager.changed.connect(_settings_listener)


	func set_share(share: float, tone: int) -> void:
		if is_nan(share):
			_fill.hide()
			return
		_fill.show()
		_fill.anchor_right = 0.05 + 0.9 * clampf(share, 0.0, 1.0)
		_fill.color = ITabPopulations._get_tone_color(tone)


	func _resize(gui_size: int) -> void:
		var multiplier := IVCoreSettings.gui_size_multipliers[gui_size]
		custom_minimum_size.x = _bar_width * multiplier


	func _settings_listener(setting: StringName, value: Variant) -> void:
		if setting == &"gui_size":
			var gui_size: int = value
			_resize(gui_size)
