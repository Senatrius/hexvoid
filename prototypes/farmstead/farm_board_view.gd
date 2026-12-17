class_name FarmBoardView
extends Node2D
## Draws a FarmSim as a plain hex grid and reports clicks and sweeps on it.
## Placeholder visuals: it only reads the simulation and never changes it.

signal hex_clicked(hex: Vector2i)
## The mouse moved over this hex with the left button held.
signal hex_swept(hex: Vector2i)

const GRID_LINE := Color("737b8c")
const HOVER_LINE := Color("ffffff")
const FARMSTEAD := Color("b5533c")
const SOIL := Color("4a3a2a")
const SPROUT := Color("5f8f3e")
const RIPE := Color("f2c84b")
const PLACEABLE := Color("6fa8dc", 0.35)
const FLASH_SECONDS := 0.15

@export_range(8.0, 96.0) var hex_size := 32.0

## Hexes drawn as valid spots for whatever is being placed.
var placeable_hexes: Array[Vector2i] = []

var _sim: FarmSim
var _map_hexes: Array[Vector2i] = []
var _hovered: Variant = null # Vector2i, or null when the mouse is off the grid.
var _flashes: Dictionary[Vector2i, float] = {}


func show_farm(sim: FarmSim, map_hexes: Array[Vector2i]) -> void:
	_sim = sim
	_map_hexes = map_hexes
	_flashes.clear()
	_sim.harvested.connect(_on_harvested)


func clear_hover() -> void:
	_hovered = null


func _process(delta: float) -> void:
	for hex in _flashes.keys():
		_flashes[hex] -= delta
		if _flashes[hex] <= 0.0:
			_flashes.erase(hex)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hovered = _hex_at(event)
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_sweep(event)
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var hex: Variant = _hex_at(event)
		if hex != null:
			hex_clicked.emit(hex)
			get_viewport().set_input_as_handled()


func _draw() -> void:
	if _sim == null:
		return
	for hex in _map_hexes:
		_draw_hex(hex, 1.0, GRID_LINE, false)
	for hex in placeable_hexes:
		_draw_hex(hex, 0.9, PLACEABLE)
	for hex in _sim.farmland:
		_draw_farmland(hex, _sim.farmland[hex])
	if _sim.has_farmstead:
		_draw_hex(_sim.farmstead_hex, 0.9, FARMSTEAD)
	if _hovered != null:
		_draw_hex(_hovered, 0.97, HOVER_LINE, false)


func _draw_farmland(hex: Vector2i, growth: float) -> void:
	_draw_hex(hex, 0.9, SOIL)
	if growth >= 1.0:
		_draw_hex(hex, 0.9, RIPE)
	elif growth > 0.0:
		_draw_hex(hex, 0.8 * growth, SOIL.lerp(SPROUT, growth))
	if _flashes.has(hex):
		_draw_hex(hex, 0.9, Color(Color.WHITE, 0.7 * _flashes[hex] / FLASH_SECONDS))


func _draw_hex(hex: Vector2i, fill: float, color: Color, filled := true) -> void:
	var points := HexMath.corners(HexMath.to_pixel(hex, hex_size), hex_size * fill)
	if filled:
		draw_colored_polygon(points, color)
	else:
		points.append(points[0])
		draw_polyline(points, color, 2.0, true)


# A fast mouse can jump over several hexes between two events, so the whole
# path since the last event counts, not just where the pointer ended up.
func _sweep(event: InputEventMouseMotion) -> void:
	var motion := make_input_local(event) as InputEventMouseMotion
	var start := motion.position - motion.relative
	for hex in HexMath.hexes_on_line(start, motion.position, hex_size):
		if _map_hexes.has(hex):
			hex_swept.emit(hex)


func _hex_at(event: InputEventMouse) -> Variant:
	var local_event := make_input_local(event) as InputEventMouse
	var hex := HexMath.from_pixel(local_event.position, hex_size)
	return hex if _map_hexes.has(hex) else null


func _on_harvested(hex: Vector2i, _by_worker: bool) -> void:
	_flashes[hex] = FLASH_SECONDS
