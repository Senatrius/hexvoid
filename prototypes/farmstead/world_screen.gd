class_name WorldScreen extends CanvasLayer
## What stands around the map of the world: the way back, and a panel about the
## region the player picked. The map itself is a [WorldMapView].

signal scouts_sent(region: WorldRegion)
signal closed

const PANEL_WIDTH := 320.0

var _world: World
var _view: WorldMapView
var _selected: WorldRegion
var _title_label := Label.new()
var _details_label := Label.new()
var _scouts_label := Label.new()
var _send_button := Button.new()
var _back_button := Button.new()


func setup(view: WorldMapView) -> void:
	_view = view
	visible = false
	_view.hex_clicked.connect(func(hex: Vector2i) -> void: select(_world.map.get_region(hex)))

	_back_button.text = "Back to the settlement (Esc)"
	_back_button.focus_mode = Control.FOCUS_NONE
	_back_button.position = Vector2(16.0, 16.0)
	_back_button.pressed.connect(close)
	add_child(_back_button)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -PANEL_WIDTH
	panel.mouse_entered.connect(_view.clear_hover)
	add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	margin.add_child(rows)
	_title_label.add_theme_font_size_override("font_size", 22)
	_send_button.focus_mode = Control.FOCUS_NONE
	_send_button.custom_minimum_size.y = 36.0
	_send_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_send_button.pressed.connect(func() -> void: scouts_sent.emit(_selected))
	for label: Label in [_details_label, _scouts_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for child: Control in [_title_label, _details_label, _send_button, _scouts_label]:
		rows.add_child(child)


func open(world: World) -> void:
	_world = world
	visible = true
	_view.set_shown(true)
	_view.show_hex_at(world.current.region if _selected == null else _selected.hex,
			_get_middle())
	refresh(world)


func close() -> void:
	if visible:
		visible = false
		_view.set_shown(false)
		closed.emit()


## Forgets what was picked on another world.
func show_world(world: World) -> void:
	_world = world
	_selected = null
	_view.selected_hex = null
	_view.show_world(world)


func select(region: WorldRegion) -> void:
	_selected = region
	_view.selected_hex = region.hex
	refresh(_world)


func refresh(world: World) -> void:
	_world = world
	if not visible:
		return
	_view.open_hexes = _get_open_hexes()
	_title_label.text = "The world" if _selected == null else _selected.display_name
	_details_label.text = "Click a region to see what is known about it.\n\n" \
			+ "Move: WASD or middle mouse\nZoom: mouse wheel" if _selected == null \
			else RegionText.describe(_selected)
	_refresh_scouts()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# Shows the button in one go: hiding it for a moment would cancel a click on it.
func _refresh_scouts() -> void:
	var scouting := _world.scouting
	var can_go := scouting.is_gate_open() and scouting.target == null and _selected != null \
			and not _selected.is_scouted and not _selected.kind.is_sea()
	var steps := scouting.get_way(_selected, _world.current.region).size() - 1 if can_go else 0
	_send_button.visible = steps > 0
	if steps > 0:
		_send_button.text = "Send scouts for %s" % CostText.cost(scouting.get_cost(steps))
		_send_button.disabled = not scouting.can_send(_selected, _world.current)
		_scouts_label.text = "They are back in %s, also while the game is closed." \
				% RegionText.duration(scouting.get_seconds(steps))
	else:
		_scouts_label.text = _get_hint(can_go)


# What to say when no scouts can be sent. [param is_too_far] means only the way is missing.
func _get_hint(is_too_far: bool) -> String:
	var scouting := _world.scouting
	if scouting.target != null:
		return "Your scouts are on their way to %s. Back in %s, also while the game is closed." \
				% [scouting.target.display_name, RegionText.duration(scouting.seconds_left)]
	if not scouting.is_gate_open():
		return "Nobody can leave yet. That takes the %s, which can be built in your settlement." \
				% _world.catalog.rules.world.gate.display_name
	if is_too_far:
		return "Too far away for now. Scout the regions on the way there first" \
				+ ("." if scouting.has_boats() else ", or find a way across the sea.")
	return "" if _selected != null \
			else "Scouts can go to the marked regions, one party at a time."


func _get_open_hexes() -> Array[Vector2i]:
	var hexes: Array[Vector2i] = []
	if not _world.scouting.is_gate_open() or _world.scouting.target != null:
		return hexes
	for region: WorldRegion in _world.map.regions.values():
		if not _world.scouting.get_way(region, _world.current.region).is_empty():
			hexes.append(region.hex)
	return hexes


# Of the part that no panel covers.
func _get_middle() -> Vector2:
	var view_size := get_viewport().get_visible_rect().size
	return Vector2((view_size.x - PANEL_WIDTH) * 0.5, view_size.y * 0.5)
