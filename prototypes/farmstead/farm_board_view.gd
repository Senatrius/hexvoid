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
	TerrainMap.Soil.FROZEN: Color("eaf4f1"),
}
const FOG := Color("35383d")
const ROAD := Color("d8c29a")
const STOREHOUSE := Color("8a7f6e")
const CARRIER := Color("fffbe8")
const TRAVELLER := Color("c58cff")
const CARRIER_EDGE := Color("3a2f22")
const ROUTE := Color(1.0, 1.0, 1.0, 0.45)
const CAMP_BORDER := Color("d89cb1ff")
## Laid over the land, so the soil colours still show.
const CLIMATE_TINTS: Dictionary[TerrainMap.Climate, Color] = {
	TerrainMap.Climate.FREEZING: Color(0.82, 0.93, 1.0, 0.36),
	TerrainMap.Climate.COLD: Color(0.75, 0.88, 1.0, 0.22),
	TerrainMap.Climate.TEMPERATE: Color(0.0, 0.0, 0.0, 0.0),
	TerrainMap.Climate.HOT: Color(1.0, 0.72, 0.3, 0.16),
	TerrainMap.Climate.SCORCHING: Color(1.0, 0.43, 0.16, 0.3),
}
const HOVER_LINE := Color("ffffff")
const SETTLEMENT := Color("2f6fb3")
const HUT := Color("5b9bd5")
const FARMSTEAD := Color("b5533c")
const LUMBER_CAMP := Color("7a4fa3")
const HUNTING_CABIN := Color("8a5a2b")
const MOUNTAIN := Color("565c66")
const ROCK_GROUND := Color("747b85")
const SAND_GROUND := Color("c4a06b")
const PEAK := Color("858d99")
const CAVE := Color("16181c")
const IMPROVED := Color("ffe9a8")
const SELECTED := Color("ffb347")
const PROGRESS := Color("ffffff")
const RUINS := Color("8d949c")
const IN_REACH := Color("ff9d5c")
const FIELD_EDGE := Color("e8d9a8")
const SPROUT := Color("7fb04f")
const RIPE := Color("f2c84b")
const TREE := Color("1f5c3a")
const TREE_IN_REACH := Color("35a35f")
const PLACEABLE := Color("8dff9c")
const FLASH_SECONDS := 0.15
const GATHER_FLASH := 0.7
const CLICK_FLASH := 0.25

@export_range(8.0, 96.0) var hex_size := 32.0

## Hexes drawn as valid spots for whatever is being placed.
var placeable_hexes: Array[Vector2i] = []
## Hexes marked as affected by the building being placed or inspected.
var reached_hexes: Array[Vector2i] = []
## The building shown in the side panel.
var selected_hex: Variant = null # Vector2i, or null.

var _sim: FarmSim
var _terrain: TerrainMap
var _hovered: Variant = null # Vector2i, or null when the mouse is off the grid.
# Mouse position on screen, or null when it is over a panel. The map moves under
# a still mouse, so the hovered hex has to be looked up again all the time.
var _mouse_position: Variant = null
# Hidden hexes next to visible ones, drawn as the edge of the unknown.
var _fog_hexes: Dictionary[Vector2i, bool] = {}
var _revealed_count := 0
# Opacity of the white flash on each hex, fading to zero.
var _flashes: Dictionary[Vector2i, float] = {}


func show_farm(sim: FarmSim, terrain: TerrainMap) -> void:
	_sim = sim
	_terrain = terrain
	_flashes.clear()
	_revealed_count = 0
	_sim.harvested.connect(
			func(hex: Vector2i, _by_worker: bool) -> void: _flash(hex, GATHER_FLASH))
	_sim.chopped.connect(_flash.bind(GATHER_FLASH))
	_sim.cave_explored.connect(_flash.bind(GATHER_FLASH))
	_sim.produced.connect(_flash.bind(CLICK_FLASH))
	_sim.ruins_explored.connect(_flash.bind(GATHER_FLASH))
	_sim.worked.connect(_flash.bind(CLICK_FLASH))


func clear_hover() -> void:
	_mouse_position = null
	_set_hovered(null)


## The area the visible part of the map takes up.
func get_revealed_rect() -> Rect2:
	var rect := Rect2(HexMath.to_pixel(_sim.settlement_hex, hex_size), Vector2.ZERO)
	for hex in _sim.revealed:
		rect = rect.expand(HexMath.to_pixel(hex, hex_size))
	return rect


func _process(delta: float) -> void:
	for hex in _flashes.keys():
		_flashes[hex] -= delta * GATHER_FLASH / FLASH_SECONDS
		if _flashes[hex] <= 0.0:
			_flashes.erase(hex)
	if _sim.revealed.size() != _revealed_count:
		_update_fog()
	if _mouse_position != null:
		_set_hovered(_hex_at(_mouse_position))
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_position = event.position
		_set_hovered(_hex_at(event.position))
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var hex: Variant = _hex_at(event.position)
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
	for hex in _fog_hexes:
		_draw_hex(hex, 0.95, FOG)
	for hex in _sim.revealed:
		if _terrain.mountains.has(hex):
			_draw_mountain(hex)
		else:
			_draw_hex(hex, 0.95, _get_ground_color(hex))
		var tint := CLIMATE_TINTS[_terrain.get_climate(hex)]
		if tint.a > 0.0:
			_draw_hex(hex, 0.95, tint)
	for hex in _sim.farmland:
		_draw_farmland(hex, _sim.farmland[hex])
	for hex in _sim.forests:
		if _sim.revealed.has(hex):
			_draw_forest(hex, _sim.forests[hex])
	for hex in reached_hexes:
		_draw_hex(hex, 0.86, IN_REACH, false)
	_draw_camp_boundary()
	_draw_roads()
	_draw_building(_sim.settlement_hex, SETTLEMENT, "C")
	for hex in _sim.huts:
		_draw_improvable(hex, HUT, "H", "")
	for hex in _sim.storehouses:
		_draw_building(hex, STOREHOUSE, "St")
	for hex in _sim.craft_buildings:
		var building := _sim.craft_buildings[hex]
		_draw_improvable(hex, building.definition.map_color, building.definition.map_letter,
				str(building.worker_count))
		_draw_progress(hex, building.progress)
	for hex in _sim.farmsteads:
		_draw_improvable(hex, FARMSTEAD, "F", str(_sim.farmsteads[hex].worker_count))
	for hex in _sim.lumber_camps:
		_draw_improvable(hex, LUMBER_CAMP, "L", str(_sim.lumber_camps[hex].worker_count))
	for hex in _sim.hunting_cabins:
		_draw_improvable(hex, HUNTING_CABIN, "Hc", str(_sim.hunting_cabins[hex].worker_count))
	for hex in _sim.get_unexplored_caves():
		_draw_cave(hex, "?", Color.WHITE)
	for hex in _sim.explored_caves:
		var mineral := _sim.explored_caves[hex]
		if _sim.mines.has(hex):
			_draw_building(hex, mineral.map_color,
					mineral.map_letter + str(_sim.mines[hex].worker_count))
			if _sim.mines[hex].level > 0:
				_draw_hex(hex, 0.8, IMPROVED, false)
			_draw_progress(hex, _sim.mines[hex].progress)
		else:
			_draw_cave(hex, mineral.map_letter, mineral.map_color.lightened(0.3))
	for hex in _sim.ruins:
		if _sim.revealed.has(hex):
			_draw_building(hex, RUINS, "?")
	for hex in _sim.landmarks:
		if _sim.revealed.has(hex):
			_draw_landmark(hex, _sim.landmarks[hex])
		if _sim.landmarks[hex].effect == LandmarkDefinition.Effect.FROZEN_LAKE:
			_draw_ice(hex, _sim.landmarks[hex])
	_draw_routes()
	_draw_carriers()
	_draw_traveller()
	for hex in placeable_hexes:
		_draw_hex(hex, 0.86, PLACEABLE, false)
	for hex in _flashes:
		_draw_hex(hex, 0.95, Color(Color.WHITE, _flashes[hex]))
	if selected_hex != null:
		_draw_hex(selected_hex, 0.97, SELECTED, false)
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


func _draw_mountain(hex: Vector2i) -> void:
	_draw_hex(hex, 0.95, MOUNTAIN)
	var center := HexMath.to_pixel(hex, hex_size)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -0.6) * hex_size,
		center + Vector2(0.6, 0.45) * hex_size,
		center + Vector2(-0.6, 0.45) * hex_size,
	]), PEAK)


func _get_ground_color(hex: Vector2i) -> Color:
	match _terrain.ground.get(hex, TerrainMap.Ground.SOIL):
		TerrainMap.Ground.ROCK:
			return ROCK_GROUND
		TerrainMap.Ground.SAND:
			return SAND_GROUND
		_:
			return SOIL_COLORS[_terrain.soil[hex]]


# A bright double ring, so a landmark stands out from everything else. A crater
# also shows as a cave inside it.
func _draw_landmark(hex: Vector2i, landmark: LandmarkDefinition) -> void:
	_draw_hex(hex, 0.96, landmark.map_color, false)
	_draw_hex(hex, 0.84, landmark.map_color, false)
	if landmark.effect != LandmarkDefinition.Effect.DEPOSIT:
		draw_circle(HexMath.to_pixel(hex, hex_size), hex_size * 0.42, Color(Color.BLACK, 0.45))
		_draw_label(hex, landmark.map_letter, landmark.map_color.lightened(0.4))


# The ice around a frozen lake, so it is clear why nothing can be built there.
func _draw_ice(center: Vector2i, landmark: LandmarkDefinition) -> void:
	for hex in HexMath.hexes_in_range(center, landmark.reach):
		if hex != center and _sim.revealed.has(hex) and _sim.transport.lasting_roads.has(hex):
			_draw_hex(hex, 0.9, Color(landmark.map_color, 0.55), true)


func _draw_cave(hex: Vector2i, label: String, label_color: Color) -> void:
	draw_circle(HexMath.to_pixel(hex, hex_size), hex_size * 0.48, CAVE)
	_draw_label(hex, label, label_color)


# A bar along the bottom that fills up as the next product gets made.
func _draw_progress(hex: Vector2i, progress: float) -> void:
	var bar := Rect2(HexMath.to_pixel(hex, hex_size) + Vector2(-0.5, 0.42) * hex_size,
			Vector2(1.0, 0.16) * hex_size)
	draw_rect(bar, Color(Color.BLACK, 0.5))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), PROGRESS)


# Better versions have their own letter and color, and a light ring.
func _draw_improvable(hex: Vector2i, color: Color, letter: String, suffix: String) -> void:
	var tier := _sim.get_current_tier(hex)
	if tier == null:
		_draw_building(hex, color, letter + suffix)
	else:
		_draw_building(hex, tier.map_color, tier.map_letter + suffix)
		_draw_hex(hex, 0.8, IMPROVED, false)


func _draw_building(hex: Vector2i, color: Color, label: String) -> void:
	_draw_hex(hex, 0.9, color)
	_draw_label(hex, label, Color.WHITE)


func _draw_label(hex: Vector2i, label: String, color: Color) -> void:
	var font_size := roundi(hex_size * 0.7)
	var baseline := HexMath.to_pixel(hex, hex_size) + Vector2(-hex_size, font_size * 0.36)
	draw_string(ThemeDB.fallback_font, baseline, label,
			HORIZONTAL_ALIGNMENT_CENTER, hex_size * 2.0, font_size, color)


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


## The visible hex at a screen position, or null.
func _hex_at(screen_point: Vector2) -> Variant:
	var point := get_global_transform_with_canvas().affine_inverse() * screen_point
	var hex := HexMath.from_pixel(point, hex_size)
	return hex if _sim.revealed.has(hex) else null


func _update_fog() -> void:
	_revealed_count = _sim.revealed.size()
	_fog_hexes.clear()
	for hex in _sim.revealed:
		for neighbor in HexMath.neighbors(hex):
			if _terrain.has_hex(neighbor) and not _sim.revealed.has(neighbor):
				_fog_hexes[neighbor] = true


func _set_hovered(hex: Variant) -> void:
	if hex == _hovered:
		return
	_hovered = hex
	hover_changed.emit(hex)


func _flash(hex: Vector2i, opacity: float) -> void:
	_flashes[hex] = maxf(opacity, _flashes.get(hex, 0.0))


# Roads join each other and whatever buildings they lead to. Unworn ways
# aren't drawn: they are just people walking across the land.
func _draw_roads() -> void:
	var width := hex_size * 0.22
	for hex in _sim.transport.roads:
		if not _sim.revealed.has(hex):
			continue
		var center := HexMath.to_pixel(hex, hex_size)
		draw_circle(center, width * 0.5, ROAD)
		for neighbor in HexMath.neighbors(hex):
			if _sim.transport.roads.has(neighbor) or _is_road_end(neighbor):
				draw_line(center, (center + HexMath.to_pixel(neighbor, hex_size)) * 0.5, ROAD, width)


func _draw_camp_boundary() -> void:
	var town_hexes: Dictionary[Vector2i, bool] = {}
	for hex in _sim.revealed:
		if _sim.is_town(hex):
			town_hexes[hex] = true

	var width := maxf(hex_size * 0.11, 2.0)
	for hex in town_hexes:
		var corners := HexMath.corners(HexMath.to_pixel(hex, hex_size), hex_size)
		var neighbors := HexMath.neighbors(hex)
		for direction in 6:
			if town_hexes.has(neighbors[direction]):
				continue
			var edge := (6 - direction) % 6
			draw_line(corners[edge], corners[(edge + 1) % 6], CAMP_BORDER, width, true)

func _is_road_end(hex: Vector2i) -> bool:
	return _sim.is_town(hex) or _sim.get_workplace(hex) != null


# A thin line from each gathering building to the craft building it supplies.
func _draw_routes() -> void:
	for hex in _sim.get_outposts():
		var target := _sim.get_route_target(hex)
		if target == FarmSim.NO_TARGET or not _sim.revealed.has(hex):
			continue
		var from := HexMath.to_pixel(hex, hex_size)
		var to := HexMath.to_pixel(target, hex_size)
		draw_dashed_line(from, to, ROUTE, hex_size * 0.07, hex_size * 0.25)


# A visitor waits at the edge of the camp.
func _draw_traveller() -> void:
	if _sim.visits.current == null:
		return
	var spot := HexMath.to_pixel(_sim.settlement_hex, hex_size) + Vector2(hex_size * 0.45, -hex_size * 0.35)
	draw_circle(spot, hex_size * 0.2, CARRIER_EDGE)
	draw_circle(spot, hex_size * 0.15, TRAVELLER)


func _draw_carriers() -> void:
	for hex in _sim.get_carrier_hexes():
		var spot := _sim.get_carrier_spot(hex)
		var way: Array[Vector2i] = spot.way
		if way.size() < 2 or not _sim.revealed.has(hex):
			continue
		var along: float = spot.along
		var position := float(way.size() - 1) * along
		var step := mini(floori(position), way.size() - 2)
		var point := HexMath.to_pixel(way[step], hex_size).lerp(
				HexMath.to_pixel(way[step + 1], hex_size), position - step)
		draw_circle(point, hex_size * 0.16, CARRIER_EDGE)
		draw_circle(point, hex_size * 0.11, CARRIER)
