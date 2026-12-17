class_name FarmBoardView
extends Node2D
## Draws a FarmSim and its terrain as a plain hex grid, and reports clicks and sweeps on it.
## Placeholder visuals: it only reads the simulation and never changes it.

signal hex_clicked(hex: Vector2i)
## The mouse moved over this hex with the left button held.
signal hex_swept(hex: Vector2i)
## The hex under the mouse changed. Null when the mouse left the grid.
signal hover_changed(hex: Variant)

const SOIL_COLORS: Dictionary[TerrainMap.Soil, Color] = {
	TerrainMap.Soil.POOR: Color("a79f8d"),
	TerrainMap.Soil.NORMAL: Color("85694a"),
	TerrainMap.Soil.RICH: Color("4b2f1e"),
}
const HOVER_LINE := Color("ffffff")
const FARMSTEAD := Color("b5533c")
const LUMBER_CAMP := Color("7a4fa3")
const IN_REACH := Color("ff9d5c")
const FIELD_EDGE := Color("e8d9a8")
const SPROUT := Color("7fb04f")
const RIPE := Color("f2c84b")
const TREE := Color("1f5c3a")
const TREE_CHOPPABLE := Color("35a35f")
const PLACEABLE := Color("6cc4ff")
const FLASH_SECONDS := 0.15

@export_range(8.0, 96.0) var hex_size := 32.0

## Hexes drawn as valid spots for whatever is being placed.
var placeable_hexes: Array[Vector2i] = []
## Forests marked as worked by the lumber camp being placed or inspected.
var reached_forests: Array[Vector2i] = []

var _sim: FarmSim
var _terrain: TerrainMap
var _hovered: Variant = null # Vector2i, or null when the mouse is off the grid.
var _flashes: Dictionary[Vector2i, float] = {}


func show_farm(sim: FarmSim, terrain: TerrainMap) -> void:
	_sim = sim
	_terrain = terrain
	_flashes.clear()
	_sim.harvested.connect(func(hex: Vector2i, _by_worker: bool) -> void: _flash(hex))
	_sim.chopped.connect(_flash)


func clear_hover() -> void:
	_set_hovered(null)


func _process(delta: float) -> void:
	for hex in _flashes.keys():
		_flashes[hex] -= delta
		if _flashes[hex] <= 0.0:
			_flashes.erase(hex)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hovered(_hex_at(event))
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
	for hex in _terrain.soil:
		_draw_hex(hex, 0.95, SOIL_COLORS[_terrain.soil[hex]])
	for hex in _sim.farmland:
		_draw_farmland(hex, _sim.farmland[hex])
	for hex in _sim.forests:
		_draw_forest(hex, _sim.forests[hex])
	for hex in placeable_hexes:
		_draw_hex(hex, 0.86, PLACEABLE, false)
	for hex in reached_forests:
		_draw_hex(hex, 0.86, IN_REACH, false)
	for hex in _flashes:
		_draw_hex(hex, 0.95, Color(Color.WHITE, 0.7 * _flashes[hex] / FLASH_SECONDS))
	if _sim.has_farmstead:
		_draw_hex(_sim.farmstead_hex, 0.9, FARMSTEAD)
	for hex in _sim.lumber_camps:
		_draw_hex(hex, 0.9, LUMBER_CAMP)
	if _hovered != null:
		_draw_hex(_hovered, 0.97, HOVER_LINE, false)


func _draw_farmland(hex: Vector2i, growth: float) -> void:
	_draw_hex(hex, 0.86, FIELD_EDGE, false)
	if growth >= 1.0:
		_draw_hex(hex, 0.74, RIPE)
	elif growth > 0.0:
		_draw_hex(hex, 0.68 * growth, SPROUT)


# Three plain triangles, small enough to leave the soil visible around them.
func _draw_forest(hex: Vector2i, growth: float) -> void:
	var is_choppable := growth >= 1.0 and _sim.can_reach_forest(hex)
	var color := TREE_CHOPPABLE if is_choppable else TREE
	var tree_size := hex_size * lerpf(0.12, 0.36, growth)
	for offset: Vector2 in [Vector2(0.0, -0.36), Vector2(-0.34, 0.24), Vector2(0.34, 0.24)]:
		var center := HexMath.to_pixel(hex, hex_size) + offset * hex_size
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0.0, -1.0) * tree_size,
			center + Vector2(0.8, 0.7) * tree_size,
			center + Vector2(-0.8, 0.7) * tree_size,
		]), color)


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
		if _terrain.soil.has(hex):
			hex_swept.emit(hex)


func _hex_at(event: InputEventMouse) -> Variant:
	var local_event := make_input_local(event) as InputEventMouse
	var hex := HexMath.from_pixel(local_event.position, hex_size)
	return hex if _terrain.soil.has(hex) else null


func _set_hovered(hex: Variant) -> void:
	if hex == _hovered:
		return
	_hovered = hex
	hover_changed.emit(hex)


func _flash(hex: Vector2i) -> void:
	_flashes[hex] = FLASH_SECONDS
