extends Node2D
## Playable test of the farmstead loop: place, grow, harvest, expand, automate.
## Connects FarmSim to the board and the side panel. No game rules live here.

@export var balance: FarmBalance
@export_range(1, 20) var map_radius := 5

var _sim: FarmSim
var _is_placing_farmland := false

@onready var _board: FarmBoardView = %Board
@onready var _panel: PanelContainer = %Panel
@onready var _hint_label: Label = %HintLabel
@onready var _food_label: Label = %FoodLabel
@onready var _farmland_label: Label = %FarmlandLabel
@onready var _worker_label: Label = %WorkerLabel
@onready var _farmland_button: Button = %FarmlandButton
@onready var _worker_button: Button = %WorkerButton
@onready var _restart_button: Button = %RestartButton


func _ready() -> void:
	_board.hex_clicked.connect(_on_hex_clicked)
	_board.hex_swept.connect(_on_hex_swept)
	_panel.mouse_entered.connect(_board.clear_hover)
	_farmland_button.pressed.connect(_on_farmland_button_pressed)
	_worker_button.pressed.connect(func() -> void: _sim.hire_worker())
	_restart_button.pressed.connect(_start_new_farm)
	get_viewport().size_changed.connect(_center_board)
	_center_board.call_deferred()
	_start_new_farm()


func _physics_process(delta: float) -> void:
	_sim.tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	var is_right_click: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT
	if _is_placing_farmland and (is_right_click or event.is_action_pressed(&"ui_cancel")):
		_set_placing_farmland(false)
		get_viewport().set_input_as_handled()


func _start_new_farm() -> void:
	var map_hexes := HexMath.hexes_in_range(Vector2i.ZERO, map_radius)
	_sim = FarmSim.new(map_hexes, balance)
	_sim.changed.connect(_refresh)
	_board.show_farm(_sim, map_hexes)
	_set_placing_farmland(false)


func _set_placing_farmland(is_placing: bool) -> void:
	_is_placing_farmland = is_placing
	_refresh()


## The first farmland is always placed by the player.
func _is_first_farmland() -> bool:
	return _sim.has_farmstead and _sim.farmland.is_empty()


func _refresh() -> void:
	_food_label.text = "Food: %d" % _sim.food
	_farmland_label.text = "Farmland: %d" % _sim.farmland.size()
	_worker_label.text = "Workers: %d" % _sim.worker_count
	_hint_label.text = _get_hint()

	_farmland_button.text = "Cancel placement" if _is_placing_farmland \
			else "New farmland (%d food)" % _sim.get_farmland_cost()
	_farmland_button.disabled = not _is_placing_farmland \
			and (_sim.farmland.is_empty() or not _sim.can_buy_farmland())
	_worker_button.text = "Hire worker (%d food)" % _sim.get_worker_cost()
	_worker_button.disabled = not _sim.can_hire_worker()

	if _is_placing_farmland or _is_first_farmland():
		_board.placeable_hexes = _sim.get_expansion_hexes()
	else:
		_board.placeable_hexes = []


func _get_hint() -> String:
	if not _sim.has_farmstead:
		return "Click any hex to place your farmstead."
	if _is_first_farmland():
		return "Place your first farmland on a blue hex. It's free."
	if _is_placing_farmland:
		return "Pick a blue hex. Right-click or Esc cancels."
	return "Click yellow farmland to harvest it, or hold and sweep across it."


func _center_board() -> void:
	var view_size := get_viewport_rect().size
	var panel_right := _panel.get_rect().end.x
	_board.position = Vector2((panel_right + view_size.x) * 0.5, view_size.y * 0.5)


func _on_hex_clicked(hex: Vector2i) -> void:
	if not _sim.has_farmstead:
		_sim.place_farmstead(hex)
	elif _is_placing_farmland or _is_first_farmland():
		# Ripe fields can still be harvested while choosing a spot.
		if _sim.buy_farmland_at(hex):
			_set_placing_farmland(false)
		else:
			_sim.harvest(hex)
	else:
		_sim.harvest(hex)


# Sweeping only ever harvests, so a drag can't buy or place anything.
func _on_hex_swept(hex: Vector2i) -> void:
	_sim.harvest(hex)


func _on_farmland_button_pressed() -> void:
	_set_placing_farmland(not _is_placing_farmland)
