extends Node2D
## Playable test of a young settlement: the opening unlocks each building in
## turn, then huts make room for workers, who are assigned to buildings.
## Connects FarmSim to the board and the side panel. No game rules live here.

enum Placing { NOTHING, FARMSTEAD, FARMLAND, LUMBER_CAMP, HUT }

const SOIL_NAMES: Dictionary[TerrainMap.Soil, String] = {
	TerrainMap.Soil.POOR: "Poor soil",
	TerrainMap.Soil.NORMAL: "Normal soil",
	TerrainMap.Soil.RICH: "Rich soil",
}

@export var balance: FarmBalance
@export_range(1, 20) var map_radius := 5

var _sim: FarmSim
var _terrain: TerrainMap
var _layout: StartingLayout
var _hovered_hex: Variant = null # Vector2i, or null.
var _placing := Placing.NOTHING

@onready var _board: FarmBoardView = %Board
@onready var _panel: PanelContainer = %Panel
@onready var _hint_label: Label = %HintLabel
@onready var _food_label: Label = %FoodLabel
@onready var _wood_label: Label = %WoodLabel
@onready var _counts_label: Label = %CountsLabel
@onready var _farmstead_button: Button = %FarmsteadButton
@onready var _farmland_button: Button = %FarmlandButton
@onready var _worker_button: Button = %WorkerButton
@onready var _camp_button: Button = %CampButton
@onready var _hut_button: Button = %HutButton
@onready var _hover_label: Label = %HoverLabel
@onready var _restart_button: Button = %RestartButton
@onready var _new_map_button: Button = %NewMapButton


func _ready() -> void:
	_board.hex_clicked.connect(_on_hex_clicked)
	_board.hex_right_clicked.connect(_on_hex_right_clicked)
	_board.hover_changed.connect(_on_hover_changed)
	_panel.mouse_entered.connect(_board.clear_hover)
	_farmstead_button.pressed.connect(_toggle_placing.bind(Placing.FARMSTEAD))
	_farmland_button.pressed.connect(_toggle_placing.bind(Placing.FARMLAND))
	_camp_button.pressed.connect(_toggle_placing.bind(Placing.LUMBER_CAMP))
	_hut_button.pressed.connect(_toggle_placing.bind(Placing.HUT))
	_worker_button.pressed.connect(func() -> void: _sim.hire_worker())
	_restart_button.pressed.connect(_start_settlement)
	_new_map_button.pressed.connect(_start_new_map)
	get_viewport().size_changed.connect(_center_board)
	_center_board.call_deferred()
	_start_new_map()


func _physics_process(delta: float) -> void:
	_sim.tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	# Right-clicks on the grid arrive through the board; this one is beside it.
	var is_right_click: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT
	if _placing != Placing.NOTHING \
			and (is_right_click or event.is_action_pressed(&"ui_cancel")):
		_set_placing(Placing.NOTHING)
		get_viewport().set_input_as_handled()


func _start_new_map() -> void:
	var map_seed := randi()
	_terrain = TerrainMap.generate(HexMath.hexes_in_range(Vector2i.ZERO, map_radius), map_seed)
	_layout = StartingLayout.generate(_terrain, map_seed)
	_start_settlement()


## Starts over on the current map.
func _start_settlement() -> void:
	_sim = FarmSim.new(_terrain, _layout, balance)
	_sim.changed.connect(_refresh)
	_board.show_farm(_sim, _terrain)
	_set_placing(Placing.NOTHING)


func _set_placing(what: Placing) -> void:
	_placing = what
	_refresh()


func _toggle_placing(what: Placing) -> void:
	_set_placing(Placing.NOTHING if _placing == what else what)


func _refresh() -> void:
	var has_farmstead := not _sim.farmsteads.is_empty()
	_food_label.text = "Food: %d" % _sim.food
	_wood_label.text = "Wood: %d" % _sim.wood
	_wood_label.visible = _sim.wood > 0 or _sim.are_lumber_camps_unlocked
	_counts_label.text = "Workers %d of %d, %d idle\nFarmland %d" % [
			_sim.worker_count, _sim.get_housing(), _sim.idle_worker_count,
			_sim.farmland.size()]
	_counts_label.visible = has_farmstead
	_hint_label.text = _get_hint()

	_refresh_placing_button(_farmstead_button, Placing.FARMSTEAD, "Farmstead",
			_sim.get_farmstead_cost(), _sim.get_farmstead_wood_cost(),
			_sim.can_afford_farmstead())
	_refresh_placing_button(_farmland_button, Placing.FARMLAND, "Farmland",
			_sim.get_farmland_cost(), 0, _sim.can_buy_farmland())
	_refresh_placing_button(_camp_button, Placing.LUMBER_CAMP, "Lumber camp",
			_sim.get_lumber_camp_cost(), _sim.get_lumber_camp_wood_cost(),
			_sim.can_afford_lumber_camp())
	_refresh_placing_button(_hut_button, Placing.HUT, "Hut",
			_sim.get_hut_cost(), _sim.get_hut_wood_cost(), _sim.can_afford_hut())
	var has_room := _sim.worker_count < _sim.get_housing()
	_worker_button.text = "Worker (%s)" % (
			_format_cost(_sim.get_worker_cost(), 0) if has_room else "no room")
	_worker_button.disabled = not _sim.can_hire_worker()
	_farmland_button.visible = has_farmstead
	_worker_button.visible = has_farmstead
	_camp_button.visible = _sim.are_lumber_camps_unlocked
	_hut_button.visible = _sim.are_huts_unlocked()

	_board.placeable_hexes = _get_placeable_hexes()
	_refresh_hover()


func _refresh_placing_button(button: Button, what: Placing, label: String,
		food_cost: int, wood_cost: int, can_afford: bool) -> void:
	button.text = "Cancel placement" if _placing == what \
			else "%s (%s)" % [label, _format_cost(food_cost, wood_cost)]
	button.disabled = _placing != what and not can_afford


func _format_cost(food_cost: int, wood_cost: int) -> String:
	if wood_cost == 0:
		return "%d food" % food_cost
	return "%d food, %d wood" % [food_cost, wood_cost]


func _get_placeable_hexes() -> Array[Vector2i]:
	match _placing:
		Placing.FARMSTEAD:
			return _sim.get_farmstead_sites()
		Placing.FARMLAND:
			return _sim.get_expansion_hexes()
		Placing.LUMBER_CAMP:
			return _sim.get_lumber_camp_sites()
		Placing.HUT:
			return _sim.get_hut_sites()
		_:
			return []


func _refresh_hover() -> void:
	_hover_label.text = _describe_hex(_hovered_hex)
	_board.reached_hexes = []
	if _hovered_hex == null:
		return
	if _is_farmstead_or_site(_hovered_hex):
		_board.reached_hexes = HexMath.hexes_in_range(_hovered_hex, balance.farmstead_reach).filter(
				func(hex: Vector2i) -> bool: return _terrain.soil.has(hex) and hex != _hovered_hex)
	elif _is_camp_or_site(_hovered_hex):
		_board.reached_hexes = _sim.get_forests_in_camp_reach(_hovered_hex)


func _is_farmstead_or_site(hex: Vector2i) -> bool:
	return _sim.farmsteads.has(hex) \
			or (_placing == Placing.FARMSTEAD and _sim.can_place_farmstead(hex))


func _is_camp_or_site(hex: Vector2i) -> bool:
	return _sim.lumber_camps.has(hex) \
			or (_placing == Placing.LUMBER_CAMP and _sim.can_place_lumber_camp(hex))


func _get_hint() -> String:
	match _placing:
		Placing.FARMSTEAD:
			return "Pick a blue-edged hex. Fields inside the orange area will grow on their own."
		Placing.FARMLAND:
			return "Pick a blue-edged hex. Trees there are cleared for good. Right-click cancels."
		Placing.LUMBER_CAMP:
			return "Pick a blue-edged hex. Orange marks the trees its workers will chop. Right-click cancels."
		Placing.HUT:
			return "Pick a blue-edged hex. Huts touch the camp or another hut. Trees there are cleared."
	if _sim.farmsteads.is_empty():
		if _sim.can_afford_farmstead():
			return "Enough food for a farmstead. Build it near the field."
		return "An abandoned field lies near your camp (C). Click it to work the land."
	if _sim.worker_count == 0:
		return "The field grows on its own now, but you still harvest it. Save up for a worker."
	if not _sim.are_lumber_camps_unlocked:
		if _sim.idle_worker_count == _sim.worker_count:
			return "Your worker is idle. Click the farmstead (F) to send them there."
		return "Your worker can explore the ancient ruins (?). Click them."
	if _sim.lumber_camps.is_empty():
		return "The ruins taught you to build lumber camps. Place one near a forest."
	if _sim.idle_worker_count > 0:
		return "You have idle workers. Click a farmstead or lumber camp to send one there."
	if _sim.huts.is_empty():
		return "The camp has little room. Save up for a hut to house more workers."
	return "The land is yours. Click fields and bright trees to speed them up."


func _describe_hex(hex: Variant) -> String:
	if hex == null:
		return "Point at a hex to inspect it."
	if hex == _sim.settlement_hex:
		return "Your camp: room for %d workers" % balance.settlement_housing
	if _sim.huts.has(hex):
		return "Hut: room for %d workers" % balance.hut_housing
	if _sim.ruins.has(hex):
		return "Ancient ruins\n%s" % ("Click to explore" if _sim.can_explore_ruins()
				else "You need a worker to explore them")
	if _sim.farmsteads.has(hex):
		return "Farmstead, fields in reach: %d\n%s" % [
				_sim.get_fields_in_farmstead_reach(hex).size(), _describe_workers(hex)]
	if _sim.lumber_camps.has(hex):
		return "%s\n%s" % [_describe_camp(hex), _describe_workers(hex)]

	var lines := PackedStringArray()
	if _is_camp_or_site(hex):
		lines.append(_describe_camp(hex))
	lines.append("%s: %d food per harvest" % [
			SOIL_NAMES[_terrain.soil[hex]], _sim.get_food_per_harvest(hex)])
	if _sim.forests.has(hex):
		lines.append("Forest: %d wood per chop" % balance.wood_per_chop if _sim.can_reach_forest(hex)
				else "Forest: needs a lumber camp nearby")
		lines.append("Clearing it gives up to %d wood once" % balance.wood_from_clearing)
	if not _sim.has_farmstead_in_reach(hex) \
			and (_sim.farmland.has(hex) or _placing == Placing.FARMLAND):
		lines.append("No farmstead in reach: grows only when clicked")
	return "\n".join(lines)


func _describe_workers(hex: Vector2i) -> String:
	return "Workers: %d (can use %d)\nClick adds one, right-click removes one" % [
			_sim.get_workplace(hex).cooldowns.size(), _sim.get_useful_worker_count(hex)]


func _describe_camp(hex: Vector2i) -> String:
	var reached := _sim.get_forests_in_camp_reach(hex)
	var shared := reached.filter(func(forest: Vector2i) -> bool:
		return _sim.lumber_camps.keys().any(func(camp: Vector2i) -> bool:
			return camp != hex and HexMath.distance(camp, forest) <= balance.camp_reach))
	var text := "Lumber camp, forests in reach: %d" % reached.size()
	if not shared.is_empty():
		text += " (%d shared with other camps)" % shared.size()
	return text


func _center_board() -> void:
	var view_size := get_viewport_rect().size
	var panel_right := _panel.get_rect().end.x
	_board.position = Vector2((panel_right + view_size.x) * 0.5, view_size.y * 0.5)


func _on_hex_clicked(hex: Vector2i) -> void:
	if _try_place(hex):
		_set_placing(Placing.NOTHING)
	elif _placing == Placing.NOTHING and _sim.get_workplace(hex) != null:
		_sim.assign_worker(hex)
	elif not _sim.explore_ruins(hex):
		# Includes clicks on land you already own while choosing a spot.
		_sim.work(hex)


func _on_hex_right_clicked(hex: Vector2i) -> void:
	if _placing != Placing.NOTHING:
		_set_placing(Placing.NOTHING)
	else:
		_sim.unassign_worker(hex)


func _try_place(hex: Vector2i) -> bool:
	match _placing:
		Placing.FARMSTEAD:
			return _sim.buy_farmstead_at(hex)
		Placing.FARMLAND:
			return _sim.buy_farmland_at(hex)
		Placing.LUMBER_CAMP:
			return _sim.buy_lumber_camp_at(hex)
		Placing.HUT:
			return _sim.buy_hut_at(hex)
		_:
			return false


func _on_hover_changed(hex: Variant) -> void:
	_hovered_hex = hex
	_refresh_hover()
