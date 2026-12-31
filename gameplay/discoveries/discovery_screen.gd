class_name DiscoveryScreen extends Control
## The discoveries on their own hex grid, over the whole screen. Making one shows
## those next to it.

signal chosen(discovery: DiscoveryDef)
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
const MIN_ZOOM := 0.4
const MAX_ZOOM := 2.0
const ZOOM_STEP := 1.15
## How far the mouse moves before a press counts as a drag, not a click.
const DRAG_THRESHOLD := 6.0
const PLACE_TEXTS: Dictionary[DiscoveryDef.Place, String] = {
	DiscoveryDef.Place.HOME_IN_COLD: "a home in the cold",
	DiscoveryDef.Place.FIELD_IN_HOT: "a field in the heat",
	DiscoveryDef.Place.FIELD_BY_MOUNTAIN: "a field next to a mountain",
	DiscoveryDef.Place.MINE_ON_LANDMARK: "a mine on a landmark",
}

var _world: World
var _discoveries: Array[DiscoveryDef] = []
var _selected: DiscoveryDef
var _hovered_hex: Variant = null
var _pan := Vector2.ZERO
var _zoom := 1.0
# Where a press started, or null when no button is held.
var _press_point: Variant = null
var _is_dragging := false
var _knowledge_label := Label.new()
var _title_label := Label.new()
var _details_label := Label.new()
var _discover_button := Button.new()
var _back_button := Button.new()


func setup(discoveries: Array[DiscoveryDef]) -> void:
	_discoveries = discoveries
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


func open(world: World) -> void:
	visible = true
	refresh(world)


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func refresh(world: World) -> void:
	_world = world
	if not visible:
		return
	if _selected != null and not world.discoveries.is_revealed(_selected):
		_selected = null
	_knowledge_label.text = "Knowledge: %s" % CostText.amount(
			world.current.storage.get_amount(world.catalog.rules.travellers.knowledge.id))
	_discover_button.visible = _selected != null and not world.discoveries.is_made(_selected)
	if _selected == null:
		_title_label.text = "Discoveries"
		_details_label.text = "Click a hex for what it allows and costs. Making one reveals " \
				+ "the hexes next to it; grey ones need something else first.\n\n" \
				+ "Drag to move, wheel to zoom, Home to centre."
	else:
		_title_label.text = _selected.display_name
		_details_label.text = _describe(_selected)
		_discover_button.text = "Discover for " + CostText.cost(
				world.discoveries.get_cost(_selected))
		_discover_button.disabled = not _can_make(_selected)
	queue_redraw()


func _can_make(discovery: DiscoveryDef) -> bool:
	return _world.discoveries.can_make(discovery, _world.current.storage)


func select(discovery: DiscoveryDef) -> void:
	_selected = discovery
	refresh(_world)


## Where the hex of the camp is drawn, in the middle of the space left of the
## details panel.
func get_origin_point() -> Vector2:
	return Vector2((size.x - PANEL_WIDTH) * 0.5, size.y * 0.5) + _pan


func get_hex_point(hex: Vector2i) -> Vector2:
	return get_origin_point() + HexMath.to_pixel(hex, _get_hex_size())


func center_view() -> void:
	_pan = Vector2.ZERO
	_zoom = 1.0
	queue_redraw()


func _get_hex_size() -> float:
	return HEX_SIZE * _zoom


func _get_hex_at(point: Vector2) -> Vector2i:
	return HexMath.from_pixel(point - get_origin_point(), _get_hex_size())


# Keeps the point under the mouse in place while zooming.
func _zoom_at(point: Vector2, factor: float) -> void:
	var new_zoom := clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	var from_origin := point - get_origin_point()
	_pan += from_origin - from_origin * (new_zoom / _zoom)
	_zoom = new_zoom
	queue_redraw()


func _describe(discovery: DiscoveryDef) -> String:
	var text := discovery.description + "."
	if _world.discoveries.is_made(discovery):
		return text + "\n\nMade."
	var missing := discovery.discovery_req.filter(
			func(earlier: DiscoveryDef) -> bool: return not _world.discoveries.is_made(earlier))
	if not missing.is_empty():
		text += "\n\nNeeds first: " + ", ".join(missing.map(
				func(earlier: DiscoveryDef) -> String: return earlier.display_name))
	if PLACE_TEXTS.has(discovery.needs_place):
		text += "\n\nNeeds %s on the map%s." % [PLACE_TEXTS[discovery.needs_place],
				"" if not _world.discoveries.has_place(discovery) else " (you have one)"]
	if discovery.needs_project != null:
		text += "\n\nNeeds %s%s." % [_name_project(discovery),
				" (it stands)" if _world.projects.has_stages(
						discovery.needs_project, discovery.needs_stages) else ""]
	return text


# The whole project, or the part of it that is enough.
static func _name_project(discovery: DiscoveryDef) -> String:
	var project := discovery.needs_project
	if discovery.needs_stages == 0:
		return "the %s" % project.display_name
	return "the %s of the %s" % [
			project.stages[discovery.needs_stages - 1].display_name.to_lower(),
			project.display_name]


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_HOME:
		center_view()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _press_point != null and not _is_dragging \
				and event.position.distance_to(_press_point) > DRAG_THRESHOLD:
			_is_dragging = true
		if _is_dragging:
			_pan += event.relative
			queue_redraw()
		var hex := _get_hex_at(event.position)
		var hovered: Variant = hex if _find_shown(hex) != null else null
		if hovered != _hovered_hex:
			_hovered_hex = hovered
			queue_redraw()
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP when event.pressed:
				_zoom_at(event.position, ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN when event.pressed:
				_zoom_at(event.position, 1.0 / ZOOM_STEP)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
				if event.pressed:
					_press_point = event.position
					_is_dragging = false
				else:
					# A left click that didn't drag picks a hex.
					if not _is_dragging and event.button_index == MOUSE_BUTTON_LEFT:
						var discovery := _find_shown(_get_hex_at(event.position))
						if discovery != null:
							select(discovery)
					_press_point = null
					_is_dragging = false
		accept_event()


func _find_shown(hex: Vector2i) -> DiscoveryDef:
	for discovery in _discoveries:
		if discovery.hex == hex and _world.discoveries.is_revealed(discovery):
			return discovery
	return null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if _world == null:
		return
	for discovery in _discoveries:
		if not _world.discoveries.is_revealed(discovery):
			continue
		var fill := LOCKED
		var text_color := DIM_TEXT
		if _world.discoveries.is_made(discovery):
			fill = ORIGIN if discovery.hex == Vector2i.ZERO else MADE
			text_color = TEXT
		elif _world.discoveries.is_available(discovery):
			fill = READY if _can_make(discovery) else WAITING
			text_color = TEXT
		var edge := EDGE
		if discovery == _selected:
			edge = SELECTED_EDGE
		elif _can_make(discovery):
			edge = AFFORDABLE_EDGE
		_draw_hex(discovery.hex, fill, edge, discovery.display_name, text_color)
	if _hovered_hex != null:
		var corners := HexMath.corners(get_hex_point(_hovered_hex), _get_hex_size() * 0.96)
		corners.append(corners[0])
		draw_polyline(corners, Color(1.0, 1.0, 1.0, 0.5), 2.0)


func _draw_hex(hex: Vector2i, fill: Color, edge: Color, name: String, text_color: Color) -> void:
	var center := get_hex_point(hex)
	var hex_size := _get_hex_size()
	draw_colored_polygon(HexMath.corners(center, hex_size * 0.94), edge)
	draw_colored_polygon(HexMath.corners(center, hex_size * 0.86), fill)
	var font := get_theme_default_font()
	var font_size := maxi(roundi(13 * _zoom), 6)
	var lines := _split_name(name)
	var line_height := font.get_height(font_size)
	var top := center.y - line_height * lines.size() * 0.5 + font.get_ascent(font_size)
	for i in lines.size():
		draw_string(font, Vector2(center.x - hex_size, top + i * line_height), lines[i],
				HORIZONTAL_ALIGNMENT_CENTER, hex_size * 2.0, font_size, text_color)


# Long names take two lines, so they fit inside the hex.
static func _split_name(name: String) -> PackedStringArray:
	var words := name.split(" ")
	if name.length() <= 10 or words.size() == 1:
		return PackedStringArray([name])
	var middle := floori(words.size() / 2.0)
	return PackedStringArray([" ".join(words.slice(0, middle)), " ".join(words.slice(middle))])
