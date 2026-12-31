class_name OverviewScreen extends ColorRect
## All goods in one list, and charts of one of them. Over the whole screen, like the
## discoveries. What it shows is up to [GoodsReport] and [StockHistory].

signal closed

const BACKGROUND := Color("1d2026")
const SIDE_WIDTH := 400.0
const FONT_SIZE := 13
const DIM := Color(1.0, 1.0, 1.0, 0.6)
const COLUMNS: Array[String] = ["", "In store", "Comes in", "Used", "People", ""]
const TOOLTIPS: Array[String] = ["", "Of what the stores can hold",
	"Per minute, over the last five minutes. Only what fits into the stores",
	"Per minute, by homes and workshops. Without what you spend",
	"Who makes it at the moment", ""]
const SPAN_NAMES: Array[String] = ["Last hour", "Last day", "Last two weeks"]
## Working everything out takes a moment, so not with every refresh.
const REFRESH_SECONDS := 1.0


# The line of one kind of goods. Its cells lie in the grid, so columns line up.
class Row:
	var name_button := Button.new()
	var cells: Array[Label] = []


var _world: World
var _selected: ResourceDef
var _span := 0
var _rows: Dictionary[ResourceDef, Row] = {}
var _grid := GridContainer.new()
var _only_made := TickBox.new()
var _title := Label.new()
var _details := Label.new()
var _span_buttons: Array[Button] = []
var _rates := LineChart.new()
var _stock := LineChart.new()
var _timer := Timer.new()


func _init() -> void:
	color = BACKGROUND
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	margin.add_child(columns)
	columns.add_child(_make_list())
	columns.add_child(_make_side())
	_timer.wait_time = REFRESH_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(_refresh)
	add_child(_timer)


func open(world: World) -> void:
	_world = world
	visible = true
	_refresh()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _make_list() -> Control:
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	var back := Button.new()
	back.text = "Back to the map (Esc)"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(close)
	top.add_child(back)
	_only_made.text = "Only what is being made"
	_only_made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_only_made.pressed.connect(_refresh)
	top.add_child(_only_made)
	rows.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	_grid.columns = COLUMNS.size()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 0)
	scroll.add_child(_grid)
	for i in COLUMNS.size():
		var label := _make_cell(i)
		label.text = COLUMNS[i]
		label.tooltip_text = TOOLTIPS[i]
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.modulate = DIM
		_grid.add_child(label)
	return rows


func _make_side() -> Control:
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = SIDE_WIDTH
	side.add_theme_constant_override("separation", 10)
	_title.add_theme_font_size_override("font_size", 20)
	side.add_child(_title)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_theme_font_size_override("font_size", FONT_SIZE)
	side.add_child(_details)
	var buttons := HBoxContainer.new()
	for i in SPAN_NAMES.size():
		var button := Button.new()
		button.text = SPAN_NAMES[i]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", FONT_SIZE)
		button.pressed.connect(_pick_span.bind(i))
		buttons.add_child(button)
		_span_buttons.append(button)
	side.add_child(buttons)
	_rates.setup("Per minute", ["Comes in", "Used"])
	_stock.setup("In store")
	for chart: LineChart in [_rates, _stock]:
		chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.add_child(chart)
	return side


func _refresh() -> void:
	if _world == null or not visible:
		return
	var entries := GoodsReport.make(_world)
	var selected: GoodsReport.Entry = null
	for row: Row in _rows.values():
		_set_row_visible(row, false)
	for entry in entries:
		if entry.resource == _selected or selected == null:
			selected = entry
		if _only_made.button_pressed and not entry.is_being_made():
			continue
		if not _rows.has(entry.resource):
			_add_row(entry.resource)
		_show_entry(_rows[entry.resource], entry)
	if selected != null:
		_selected = selected.resource
		_show_details(selected)


func _show_entry(row: Row, entry: GoodsReport.Entry) -> void:
	_set_row_visible(row, true)
	row.name_button.set_pressed_no_signal(entry.resource == _selected)
	var texts: Array[String] = [
		"%s / %s" % [CostText.amount(entry.amount), CostText.amount(entry.capacity)],
		_format_rate(entry.comes_in), _format_rate(entry.used),
		str(entry.worker_count) if not entry.makers.is_empty() else "-", _describe_state(entry)]
	for i in texts.size():
		row.cells[i].text = texts[i]


func _show_details(entry: GoodsReport.Entry) -> void:
	_title.text = entry.resource.display_name
	var lines := PackedStringArray([
		"%s came in so far" % CostText.amount(entry.total),
		"Made by: %s" % _name_places(entry.makers),
		"Used by: %s" % _name_places(entry.users,
				_world.current.upkeep.get_all_needs().has(entry.resource)),
	])
	_details.text = "\n".join(lines)
	for i in _span_buttons.size():
		_span_buttons[i].set_pressed_no_signal(i == _span)
	var points := _world.current.history.spans[_span]
	var id := entry.resource.id
	_rates.show_lines([points.get_line(id, StockHistory.Line.COMES_IN),
			points.get_line(id, StockHistory.Line.USED)], points.seconds_per_point,
			points.most_points)
	_stock.show_lines([points.get_line(id, StockHistory.Line.STOCK)],
			points.seconds_per_point, points.most_points)


# Why it isn't as it should be. The most urgent only.
func _describe_state(entry: GoodsReport.Entry) -> String:
	if entry.shortage != null:
		return NeedsList.describe(entry.shortage)
	if entry.stall != null:
		return "Full: %d for nothing" % entry.stall.idle_count
	if entry.amount >= entry.capacity * Stalls.FULL:
		return "Full"
	var production := _world.current.production
	for building in entry.makers:
		if building.worker_count > 0 and building.definition.production != null:
			var problem := WorkList.describe_problem(
					_world.current, building, production.get_recipe(building))
			if not problem.is_empty():
				return "%s: %s" % [building.definition.display_name, problem]
	return ""


# "Forge (3 people), Workshop". Buildings of a kind are one entry.
static func _name_places(buildings: Array[BuildingInstance], has_upkeep := false) -> String:
	var workers: Dictionary[String, int] = {}
	for building in buildings:
		var place := building.definition.display_name
		workers[place] = workers.get(place, 0) + building.worker_count
	var parts := PackedStringArray()
	for place in workers:
		parts.append("%s (%d)" % [place, workers[place]])
	if has_upkeep:
		parts.append("upkeep")
	return "nobody here" if parts.is_empty() else ", ".join(parts)


static func _format_rate(per_minute: float) -> String:
	if per_minute < 0.05:
		return "-"
	return CostText.amount(roundf(per_minute)) if per_minute >= 10.0 \
			else str(snappedf(per_minute, 0.1))


func _pick(resource: ResourceDef) -> void:
	_selected = resource
	_refresh()


func _pick_span(index: int) -> void:
	_span = index
	_refresh()


func _add_row(resource: ResourceDef) -> void:
	var row := Row.new()
	row.name_button.text = resource.display_name
	row.name_button.toggle_mode = true
	row.name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.name_button.focus_mode = Control.FOCUS_NONE
	row.name_button.add_theme_font_size_override("font_size", FONT_SIZE)
	row.name_button.pressed.connect(_pick.bind(resource))
	_grid.add_child(row.name_button)
	for i in range(1, COLUMNS.size()):
		var cell := _make_cell(i)
		row.cells.append(cell)
		_grid.add_child(cell)
	_rows[resource] = row


static func _set_row_visible(row: Row, is_shown: bool) -> void:
	row.name_button.visible = is_shown
	for cell in row.cells:
		cell.visible = is_shown


# Numbers stand at the right, so their digits line up.
static func _make_cell(column: int) -> Label:
	var cell := Label.new()
	cell.add_theme_font_size_override("font_size", FONT_SIZE)
	if column == COLUMNS.size() - 1:
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.clip_text = true
	elif column > 0:
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return cell
