class_name FarmBoardView
extends Node2D
## Draws a FarmSim and its terrain as a plain hex grid, and reports clicks on it.
## Placeholder visuals: it only reads the simulation and never changes it.

signal hex_clicked(hex: Vector2i)
signal hex_right_clicked(hex: Vector2i)
## The hex under the mouse changed. Null when the mouse left the grid.
signal hover_changed(hex: Variant)

const SOIL_COLORS: Dictionary[TerrainMap.Soil, Color] = {
	TerrainMap.Soil.POOR: Color("a79f8d"),
	TerrainMap.Soil.NORMAL: Color("85694a"),
	TerrainMap.Soil.RICH: Color("4b2f1e"),
}
const HOVER_LINE := Color("ffffff")
const SETTLEMENT := Color("2f6fb3")
const HUT := Color("5b9bd5")
const FARMSTEAD := Color("b5533c")
const LUMBER_CAMP := Color("7a4fa3")
const RUINS := Color("8d949c")
const IN_REACH := Color("ff9d5c")
const FIELD_EDGE := Color("e8d9a8")
const SPROUT := Color("7fb04f")
const RIPE := Color("f2c84b")
const TREE := Color("1f5c3a")
const TREE_IN_REACH := Color("35a35f")
const PLACEABLE := Color("6cc4ff")
const FLASH_SECONDS := 0.15
const GATHER_FLASH := 0.7
const CLICK_FLASH := 0.25

@export_range(8.0, 96.0) var hex_size := 32.0

## Hexes drawn as valid spots for whatever is being placed.
var placeable_hexes: Array[Vector2i] = []
## Hexes marked as affected by the building being placed or inspected.
var reached_hexes: Array[Vector2i] = []

var _sim: FarmSim
var _terrain: TerrainMap
var _hovered: Variant = null # Vector2i, or null when the mouse is off the grid.
# Opacity of the white flash on each hex, fading to zero.
var _flashes: Dictionary[Vector2i, float] = {}


func show_farm(sim: FarmSim, terrain: TerrainMap) -> void:
	_sim = sim
	_terrain = terrain
	_flashes.clear()
	_sim.harvested.connect(
			func(hex: Vector2i, _by_worker: bool) -> void: _flash(hex, GATHER_FLASH))
	_sim.chopped.connect(_flash.bind(GATHER_FLASH))
	_sim.ruins_explored.connect(_flash.bind(GATHER_FLASH))
	_sim.worked.connect(_flash.bind(CLICK_FLASH))


func clear_hover() -> void:
	_set_hovered(null)


func _process(delta: float) -> void:
	for hex in _flashes.keys():
		_flashes[hex] -= delta * GATHER_FLASH / FLASH_SECONDS
		if _flashes[hex] <= 0.0:
			_flashes.erase(hex)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hovered(_hex_at(event))
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var hex: Variant = _hex_at(event)
		if hex == null:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			hex_clicked.emit(hex)
		else:
			hex_right_clicked.emit(hex)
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
	for hex in reached_hexes:
		_draw_hex(hex, 0.86, IN_REACH, false)
	for hex in _flashes:
		_draw_hex(hex, 0.95, Color(Color.WHITE, _flashes[hex]))
	_draw_building(_sim.settlement_hex, SETTLEMENT, "C")
	for hex in _sim.huts:
		_draw_building(hex, HUT, "H")
	for hex in _sim.craft_buildings:
		var building := _sim.craft_buildings[hex]
		_draw_building(hex, building.definition.map_color,
				building.definition.map_letter + str(building.cooldowns.size()))
	for hex in _sim.farmsteads:
		_draw_building(hex, FARMSTEAD, "F%d" % _sim.farmsteads[hex].cooldowns.size())
	for hex in _sim.lumber_camps:
		_draw_building(hex, LUMBER_CAMP, "L%d" % _sim.lumber_camps[hex].cooldowns.size())
	for hex in _sim.ruins:
		_draw_building(hex, RUINS, "?")
	if _hovered != null:
		_draw_hex(_hovered, 0.97, HOVER_LINE, false)


# A dashed edge means no farmstead is in reach, so only clicks make it grow.
func _draw_farmland(hex: Vector2i, growth: float) -> void:
	if _sim.has_farmstead_in_reach(hex):
		_draw_hex(hex, 0.86, FIELD_EDGE, false)
	else:
		_draw_dashed_hex(hex, 0.86, FIELD_EDGE)
	if growth >= 1.0:
		_draw_hex(hex, 0.74, RIPE)
	elif growth > 0.0:
		_draw_hex(hex, 0.68 * growth, SPROUT)


# Three plain triangles, small enough to leave the soil visible around them.
func _draw_forest(hex: Vector2i, growth: float) -> void:
	var color := TREE_IN_REACH if _sim.can_reach_forest(hex) else TREE
	var tree_size := hex_size * lerpf(0.12, 0.36, growth)
	for offset: Vector2 in [Vector2(0.0, -0.36), Vector2(-0.34, 0.24), Vector2(0.34, 0.24)]:
		var center := HexMath.to_pixel(hex, hex_size) + offset * hex_size
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0.0, -1.0) * tree_size,
			center + Vector2(0.8, 0.7) * tree_size,
			center + Vector2(-0.8, 0.7) * tree_size,
		]), color)


func _draw_building(hex: Vector2i, color: Color, label: String) -> void:
	_draw_hex(hex, 0.9, color)
	var font_size := roundi(hex_size * 0.7)
	var baseline := HexMath.to_pixel(hex, hex_size) + Vector2(-hex_size, font_size * 0.36)
	draw_string(ThemeDB.fallback_font, baseline, label,
			HORIZONTAL_ALIGNMENT_CENTER, hex_size * 2.0, font_size)


func _draw_hex(hex: Vector2i, fill: float, color: Color, filled := true) -> void:
	var points := HexMath.corners(HexMath.to_pixel(hex, hex_size), hex_size * fill)
	if filled:
		draw_colored_polygon(points, color)
	else:
		points.append(points[0])
		draw_polyline(points, color, 2.0, true)


func _draw_dashed_hex(hex: Vector2i, fill: float, color: Color) -> void:
	var points := HexMath.corners(HexMath.to_pixel(hex, hex_size), hex_size * fill)
	for i in points.size():
		draw_dashed_line(points[i], points[(i + 1) % points.size()], color, 3.0, hex_size * 0.18)


func _hex_at(event: InputEventMouse) -> Variant:
	var local_event := make_input_local(event) as InputEventMouse
	var hex := HexMath.from_pixel(local_event.position, hex_size)
	return hex if _terrain.soil.has(hex) else null


func _set_hovered(hex: Variant) -> void:
	if hex == _hovered:
		return
	_hovered = hex
	hover_changed.emit(hex)


func _flash(hex: Vector2i, opacity: float) -> void:
	_flashes[hex] = maxf(opacity, _flashes.get(hex, 0.0))
