extends Node2D
## Playable test of the farmstead loop on varied land: soil decides how much a
## field gives, and each forest is either chopped for wood or cleared for soil.
## Connects FarmSim to the board and the side panel. No game rules live here.

@export var balance: FarmBalance
@export_range(1, 20) var map_radius := 5

const SOIL_NAMES: Dictionary[TerrainMap.Soil, String] = {
	TerrainMap.Soil.POOR: "Poor soil",
	TerrainMap.Soil.NORMAL: "Normal soil",
	TerrainMap.Soil.RICH: "Rich soil",
}

var _sim: FarmSim
var _terrain: TerrainMap
var _hovered_hex: Variant = null # Vector2i, or null.
var _is_placing_farmland := false

@onready var _board: FarmBoardView = %Board
@onready var _panel: PanelContainer = %Panel
@onready var _hint_label: Label = %HintLabel
@onready var _food_label: Label = %FoodLabel
@onready var _wood_label: Label = %WoodLabel
@onready var _farmland_label: Label = %FarmlandLabel
@onready var _worker_label: Label = %WorkerLabel
@onready var _farmland_button: Button = %FarmlandButton
@onready var _worker_button: Button = %WorkerButton
@onready var _hover_label: Label = %HoverLabel
@onready var _restart_button: Button = %RestartButton
@onready var _new_map_button: Button = %NewMapButton


func _ready() -> void:
	_board.hex_clicked.connect(_on_hex_clicked)
	_board.hex_swept.connect(_on_hex_swept)
	_board.hover_changed.connect(_on_hover_changed)
	_panel.mouse_entered.connect(_board.clear_hover)
	_farmland_button.pressed.connect(_on_farmland_button_pressed)
	_worker_button.pressed.connect(func() -> void: _sim.hire_worker())
	_restart_button.pressed.connect(_start_new_farm)
	_new_map_button.pressed.connect(_start_new_map)
	get_viewport().size_changed.connect(_center_board)
	_center_board.call_deferred()
	_start_new_map()


func _physics_process(delta: float) -> void:
	_sim.tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	var is_right_click: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT
	if _is_placing_farmland and (is_right_click or event.is_action_pressed(&"ui_cancel")):
		_set_placing_farmland(false)
		get_viewport().set_input_as_handled()


func _start_new_map() -> void:
	_terrain = TerrainMap.generate(HexMath.hexes_in_range(Vector2i.ZERO, map_radius), randi())
	_start_new_farm()


## Starts over on the current map.
func _start_new_farm() -> void:
	_sim = FarmSim.new(_terrain, balance)
	_sim.changed.connect(_refresh)
	_board.show_farm(_sim, _terrain)
	_set_placing_farmland(false)


func _set_placing_farmland(is_placing: bool) -> void:
	_is_placing_farmland = is_placing
	_refresh()


## The first farmland is always placed by the player.
func _is_first_farmland() -> bool:
	return _sim.has_farmstead and _sim.farmland.is_empty()


func _refresh() -> void:
	_food_label.text = "Food: %d" % _sim.food
	_wood_label.text = "Wood: %d" % _sim.wood
	_farmland_label.text = "Farmland: %d" % _sim.farmland.size()
	_worker_label.text = "Workers: %d" % _sim.worker_count
	_hint_label.text = _get_hint()
	_hover_label.text = _describe_hex(_hovered_hex)

	_farmland_button.text = "Cancel placement" if _is_placing_farmland \
			else "New farmland (%d food)" % _sim.get_farmland_cost()
	_farmland_button.disabled = not _is_placing_farmland \
			and (_sim.farmland.is_empty() or not _sim.can_buy_farmland())
	_worker_button.text = "Hire worker (%d food, %d wood)" % [
			_sim.get_worker_cost(), _sim.get_worker_wood_cost()]
	_worker_button.disabled = not _sim.can_hire_worker()

	if _is_placing_farmland or _is_first_farmland():
		_board.placeable_hexes = _sim.get_expansion_hexes()
	else:
		_board.placeable_hexes = []


func _get_hint() -> String:
	if not _sim.has_farmstead:
		return "Place your farmstead on any hex without trees."
	if _is_first_farmland():
		return "Place your first farmland on a blue-edged hex. It's free."
	if _is_placing_farmland:
		return "Pick a blue-edged hex. Trees there are cleared for good. Right-click cancels."
	return "Hold and sweep over yellow fields and bright trees to gather."


func _describe_hex(hex: Variant) -> String:
	if hex == null:
		return "Point at a hex to inspect it."
	var lines := PackedStringArray()
	lines.append("%s: %d food per harvest" % [
			SOIL_NAMES[_terrain.soil[hex]], _sim.get_food_per_harvest(hex)])
	if _sim.forests.has(hex):
		lines.append("Forest: %d wood per chop" % balance.wood_per_chop if _sim.can_reach_forest(hex)
				else "Forest: too far from your land to chop")
		lines.append("Clearing it gives up to %d wood once" % balance.wood_from_clearing)
	return "\n".join(lines)


func _center_board() -> void:
	var view_size := get_viewport_rect().size
	var panel_right := _panel.get_rect().end.x
	_board.position = Vector2((panel_right + view_size.x) * 0.5, view_size.y * 0.5)


func _on_hex_clicked(hex: Vector2i) -> void:
	if not _sim.has_farmstead:
		_sim.place_farmstead(hex)
	elif _is_placing_farmland or _is_first_farmland():
		# Ripe fields can still be gathered while choosing a spot.
		if _sim.buy_farmland_at(hex):
			_set_placing_farmland(false)
		else:
			_sim.gather(hex)
	else:
		_sim.gather(hex)


# Sweeping only ever gathers, so a drag can't buy, place or clear anything.
func _on_hex_swept(hex: Vector2i) -> void:
	_sim.gather(hex)


func _on_hover_changed(hex: Variant) -> void:
	_hovered_hex = hex
	_hover_label.text = _describe_hex(hex)


func _on_farmland_button_pressed() -> void:
	_set_placing_farmland(not _is_placing_farmland)
