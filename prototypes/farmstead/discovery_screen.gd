class_name DiscoveryScreen
extends Control
## The discovery grid on a screen of its own: hexes around the camp, each one a
## discovery. Made ones reveal their neighbours, which stay greyed out until
## what they need is made. Click a hex for its details and to make it.

## The player wants to make this discovery.
signal chosen(discovery: DiscoveryDefinition)
signal closed

const HEX_SIZE := 58.0
const PANEL_WIDTH := 300.0
const BACKGROUND := Color("1d2026")
const ORIGIN := Color("2f6fb3")
const MADE := Color("c9a227")
const READY := Color("4f6b52")
const WAITING := Color("3d4450")
const LOCKED := Color("2b2f36")
const EDGE := Color("14161a")
const AFFORDABLE_EDGE := Color("8dff9c")
const SELECTED_EDGE := Color("ffb347")
const TEXT := Color("f2f2f2")
const DIM_TEXT := Color(1.0, 1.0, 1.0, 0.4)

var _sim: FarmSim
var _discoveries: Array[DiscoveryDefinition] = []
var _describe_cost: Callable
var _selected: DiscoveryDefinition
var _hovered_hex: Variant = null
var _knowledge_label := Label.new()
var _title_label := Label.new()
var _details_label := Label.new()
var _discover_button := Button.new()
var _back_button := Button.new()


## [param describe_cost] turns a cost by ingredient into text.
func setup(discoveries: Array[DiscoveryDefinition], describe_cost: Callable) -> void:
	_discoveries = discoveries
	_describe_cost = describe_cost
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_back_button.text = "Back to the map (Esc)"
	_back_button.focus_mode = Control.FOCUS_NONE
	_back_button.position = Vector2(16.0, 16.0)
	_back_button.pressed.connect(close)
	add_child(_back_button)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -PANEL_WIDTH
	add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	margin.add_child(rows)
	_knowledge_label.add_theme_font_size_override("font_size", 19)
	_title_label.add_theme_font_size_override("font_size", 22)
	_details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_discover_button.focus_mode = Control.FOCUS_NONE
	_discover_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_discover_button.custom_minimum_size.y = 36.0
	_discover_button.pressed.connect(func() -> void:
		if _selected != null:
			chosen.emit(_selected))
	for child: Control in [_knowledge_label, _title_label, _details_label, _discover_button]:
		rows.add_child(child)


func open(sim: FarmSim) -> void:
	visible = true
	refresh(sim)


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func refresh(sim: FarmSim) -> void:
	_sim = sim
	if not visible:
		return
	if _selected != null and not sim.is_discovery_revealed(_selected):
		_selected = null
	_knowledge_label.text = "Knowledge: %s" % CostText.amount(sim.get_knowledge())
	_discover_button.visible = _selected != null and not sim.is_discovered(_selected)
	if _selected == null:
		_title_label.text = "Discoveries"
		_details_label.text = "Click a hex for what it allows and costs. Making one reveals " \
				+ "the hexes next to it; grey ones need something else first."
	else:
		_title_label.text = _selected.display_name
		_details_label.text = _describe(_selected)
		_discover_button.text = "Discover for " + _describe_cost.call(
				sim.get_discovery_cost(_selected))
		_discover_button.disabled = not sim.can_discover(_selected)
	queue_redraw()


func select(discovery: DiscoveryDefinition) -> void:
	_selected = discovery
	refresh(_sim)


## Where the hex of the camp is drawn, in the middle of the space left of the
## details panel.
func get_origin_point() -> Vector2:
	return Vector2((size.x - PANEL_WIDTH) * 0.5, size.y * 0.5)


func get_hex_point(hex: Vector2i) -> Vector2:
	return get_origin_point() + HexMath.to_pixel(hex, HEX_SIZE)


func _describe(discovery: DiscoveryDefinition) -> String:
	var text := discovery.description + "."
	if _sim.is_discovered(discovery):
		return text + "\n\nMade."
	var missing := discovery.prerequisites.filter(
			func(earlier: DiscoveryDefinition) -> bool: return not _sim.is_discovered(earlier))
	if not missing.is_empty():
		return text + "\n\nNeeds first: " + ", ".join(missing.map(
				func(earlier: DiscoveryDefinition) -> String: return earlier.display_name))
	return text


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hex := HexMath.from_pixel(event.position - get_origin_point(), HEX_SIZE)
		var hovered: Variant = hex if _find_shown(hex) != null else null
		if hovered != _hovered_hex:
			_hovered_hex = hovered
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var discovery := _find_shown(
				HexMath.from_pixel(event.position - get_origin_point(), HEX_SIZE))
		if discovery != null:
			select(discovery)
		accept_event()


func _find_shown(hex: Vector2i) -> DiscoveryDefinition:
	for discovery in _discoveries:
		if discovery.grid_hex == hex and _sim.is_discovery_revealed(discovery):
			return discovery
	return null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if _sim == null:
		return
	_draw_hex(FarmSim.DISCOVERY_ORIGIN, ORIGIN, EDGE, "Camp", TEXT)
	for discovery in _discoveries:
		if not _sim.is_discovery_revealed(discovery):
			continue
		var fill := LOCKED
		var text_color := DIM_TEXT
		if _sim.is_discovered(discovery):
			fill = MADE
			text_color = TEXT
		elif _sim.is_discovery_available(discovery):
			fill = READY if _sim.can_discover(discovery) else WAITING
			text_color = TEXT
		var edge := EDGE
		if discovery == _selected:
			edge = SELECTED_EDGE
		elif _sim.can_discover(discovery):
			edge = AFFORDABLE_EDGE
		_draw_hex(discovery.grid_hex, fill, edge, discovery.display_name, text_color)
	if _hovered_hex != null:
		var corners := HexMath.corners(get_hex_point(_hovered_hex), HEX_SIZE * 0.96)
		corners.append(corners[0])
		draw_polyline(corners, Color(1.0, 1.0, 1.0, 0.5), 2.0)


func _draw_hex(hex: Vector2i, fill: Color, edge: Color, name: String, text_color: Color) -> void:
	var center := get_hex_point(hex)
	draw_colored_polygon(HexMath.corners(center, HEX_SIZE * 0.94), edge)
	draw_colored_polygon(HexMath.corners(center, HEX_SIZE * 0.86), fill)
	var font := get_theme_default_font()
	var font_size := 13
	var lines := _split_name(name)
	var line_height := font.get_height(font_size)
	var top := center.y - line_height * lines.size() * 0.5 + font.get_ascent(font_size)
	for i in lines.size():
		draw_string(font, Vector2(center.x - HEX_SIZE, top + i * line_height), lines[i],
				HORIZONTAL_ALIGNMENT_CENTER, HEX_SIZE * 2.0, font_size, text_color)


# Long names take two lines, so they fit inside the hex.
static func _split_name(name: String) -> PackedStringArray:
	var words := name.split(" ")
	if name.length() <= 10 or words.size() == 1:
		return PackedStringArray([name])
	var middle := floori(words.size() / 2.0)
	return PackedStringArray([" ".join(words.slice(0, middle)), " ".join(words.slice(middle))])
