extends Node2D
## Playable test of the farmstead loop on varied land: soil decides how much a
## field gives, each forest is either chopped for wood or cleared for soil, and
## lumber camps chop the forests around them.
## Connects FarmSim to the board and the side panel. No game rules live here.

enum Placing { NOTHING, FARMLAND, LUMBER_CAMP }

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
var _placing := Placing.NOTHING

@onready var _board: FarmBoardView = %Board
@onready var _panel: PanelContainer = %Panel
@onready var _hint_label: Label = %HintLabel
@onready var _food_label: Label = %FoodLabel
@onready var _wood_label: Label = %WoodLabel
@onready var _farmland_label: Label = %FarmlandLabel
@onready var _worker_label: Label = %WorkerLabel
@onready var _farmland_button: Button = %FarmlandButton
@onready var _worker_button: Button = %WorkerButton
@onready var _camp_label: Label = %CampLabel
@onready var _camp_button: Button = %CampButton
@onready var _hover_label: Label = %HoverLabel
@onready var _restart_button: Button = %RestartButton
@onready var _new_map_button: Button = %NewMapButton


func _ready() -> void:
	_board.hex_clicked.connect(_on_hex_clicked)
	_board.hex_swept.connect(_on_hex_swept)
	_board.hover_changed.connect(_on_hover_changed)
	_panel.mouse_entered.connect(_board.clear_hover)
	_farmland_button.pressed.connect(_toggle_placing.bind(Placing.FARMLAND))
	_camp_button.pressed.connect(_toggle_placing.bind(Placing.LUMBER_CAMP))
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
	if _placing != Placing.NOTHING \
			and (is_right_click or event.is_action_pressed(&"ui_cancel")):
		_set_placing(Placing.NOTHING)
		get_viewport().set_input_as_handled()


func _start_new_map() -> void:
	_terrain = TerrainMap.generate(HexMath.hexes_in_range(Vector2i.ZERO, map_radius), randi())
	_start_new_farm()


## Starts over on the current map.
func _start_new_farm() -> void:
	_sim = FarmSim.new(_terrain, balance)
	_sim.changed.connect(_refresh)
	_board.show_farm(_sim, _terrain)
	_set_placing(Placing.NOTHING)


func _set_placing(what: Placing) -> void:
	_placing = what
	_refresh()


func _toggle_placing(what: Placing) -> void:
	_set_placing(Placing.NOTHING if _placing == what else what)


## The first farmland is always placed by the player.
func _is_first_farmland() -> bool:
	return _sim.has_farmstead and _sim.farmland.is_empty()


func _refresh() -> void:
	_food_label.text = "Food: %d" % _sim.food
	_wood_label.text = "Wood: %d" % _sim.wood
	_farmland_label.text = "Farmland: %d" % _sim.farmland.size()
	_worker_label.text = "Workers: %d" % _sim.worker_count
	_camp_label.text = "Lumber camps: %d" % _sim.lumber_camps.size()
	_hint_label.text = _get_hint()

	_farmland_button.text = "Cancel placement" if _placing == Placing.FARMLAND \
			else "New farmland (%d food)" % _sim.get_farmland_cost()
	_farmland_button.disabled = _placing != Placing.FARMLAND \
			and (_sim.farmland.is_empty() or not _sim.can_buy_farmland())
	_camp_button.text = "Cancel placement" if _placing == Placing.LUMBER_CAMP \
			else "Lumber camp (%d food, %d wood)" % [
			_sim.get_lumber_camp_cost(), _sim.get_lumber_camp_wood_cost()]
	_camp_button.disabled = _placing != Placing.LUMBER_CAMP \
			and (_sim.farmland.is_empty() or not _sim.can_afford_lumber_camp())
	_worker_button.text = "Hire worker (%d food, %d wood)" % [
			_sim.get_worker_cost(), _sim.get_worker_wood_cost()]
	_worker_button.disabled = not _sim.can_hire_worker()

	if _placing == Placing.LUMBER_CAMP:
		_board.placeable_hexes = _sim.get_lumber_camp_sites()
	elif _placing == Placing.FARMLAND or _is_first_farmland():
		_board.placeable_hexes = _sim.get_expansion_hexes()
	else:
		_board.placeable_hexes = []
	_refresh_hover()


func _refresh_hover() -> void:
	_hover_label.text = _describe_hex(_hovered_hex)
	if _hovered_hex != null and _is_camp_or_camp_site(_hovered_hex):
		_board.reached_forests = _sim.get_forests_in_camp_reach(_hovered_hex)
	else:
		_board.reached_forests = []


func _is_camp_or_camp_site(hex: Vector2i) -> bool:
	return _sim.lumber_camps.has(hex) \
			or (_placing == Placing.LUMBER_CAMP and _sim.can_place_lumber_camp(hex))


func _get_hint() -> String:
	if not _sim.has_farmstead:
		return "Place your farmstead on any hex without trees."
	if _is_first_farmland():
		return "Place your first farmland on a blue-edged hex. It's free."
	if _placing == Placing.LUMBER_CAMP:
		return "Pick a blue-edged hex. Orange marks the trees it will chop. Right-click cancels."
	if _placing == Placing.FARMLAND:
		return "Pick a blue-edged hex. Trees there are cleared for good. Right-click cancels."
	return "Hold and sweep over yellow fields and bright trees to gather."


func _describe_hex(hex: Variant) -> String:
	if hex == null:
		return "Point at a hex to inspect it."
	var lines := PackedStringArray()
	if _is_camp_or_camp_site(hex):
		lines.append(_describe_camp(hex))
	if _sim.lumber_camps.has(hex):
		return "\n".join(lines)
	lines.append("%s: %d food per harvest" % [
			SOIL_NAMES[_terrain.soil[hex]], _sim.get_food_per_harvest(hex)])
	if _sim.forests.has(hex):
		lines.append("Forest: %d wood per chop" % balance.wood_per_chop if _sim.can_reach_forest(hex)
				else "Forest: too far from your land to chop")
		lines.append("Clearing it gives up to %d wood once" % balance.wood_from_clearing)
	return "\n".join(lines)


func _describe_camp(hex: Vector2i) -> String:
	var reached := _sim.get_forests_in_camp_reach(hex)
	var shared := reached.filter(func(forest: Vector2i) -> bool:
		return _sim.lumber_camps.keys().any(func(camp: Vector2i) -> bool:
			return camp != hex and HexMath.distance(camp, forest) <= balance.camp_reach))
	var text := "Lumber camp: %d forests in reach" % reached.size()
	if not shared.is_empty():
		text += ", %d shared with other camps" % shared.size()
	return text


func _center_board() -> void:
	var view_size := get_viewport_rect().size
	var panel_right := _panel.get_rect().end.x
	_board.position = Vector2((panel_right + view_size.x) * 0.5, view_size.y * 0.5)


func _on_hex_clicked(hex: Vector2i) -> void:
	if not _sim.has_farmstead:
		_sim.place_farmstead(hex)
	elif _try_place(hex):
		_set_placing(Placing.NOTHING)
	else:
		# Includes clicks on ripe land while choosing a spot.
		_sim.gather(hex)


func _try_place(hex: Vector2i) -> bool:
	if _placing == Placing.LUMBER_CAMP:
		return _sim.buy_lumber_camp_at(hex)
	if _placing == Placing.FARMLAND or _is_first_farmland():
		return _sim.buy_farmland_at(hex)
	return false


# Sweeping only ever gathers, so a drag can't buy, place or clear anything.
func _on_hex_swept(hex: Vector2i) -> void:
	_sim.gather(hex)


func _on_hover_changed(hex: Variant) -> void:
	_hovered_hex = hex
	_refresh_hover()
