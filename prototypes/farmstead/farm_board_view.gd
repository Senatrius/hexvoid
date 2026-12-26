class_name FarmBoardView extends Node2D
## Draws a [World] as a plain hex grid, and reports clicks on it.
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
const CARRIER := Color("fffbe8")
const STAR_PIECE := Color("fff3b0")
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
const MOUNTAIN := Color("565c66")
const ROCK_GROUND := Color("747b85")
const SAND_GROUND := Color("c4a06b")
const PEAK := Color("858d99")
const CAVE := Color("16181c")
const BUILDING_SITE := Color("5b5048")
const IMPROVED := Color("ffe9a8")
const SELECTED := Color("ffb347")
const PROGRESS := Color("ffffff")
const RUINS := Color("8d949c")
const IN_REACH := Color("ff9d5c")
const WATER := Color("3f7fa8")
const ICE := Color(0.8, 0.92, 1.0, 0.55)
const FIELD_EDGE := Color("e8d9a8")
const SPROUT := Color("7fb04f")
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

var _world: World
var _settlement: Settlement
var _map: WorldMap
var _hovered: Variant = null # Vector2i, or null when the mouse is off the grid.
# Mouse position on screen, or null when it is over a panel. The map moves under
# a still mouse, so the hovered hex has to be looked up again all the time.
var _mouse_position: Variant = null
# Hidden hexes next to visible ones, drawn as the edge of the unknown.
var _fog_hexes: Dictionary[Vector2i, bool] = {}
var _revealed_count := 0
# Opacity of the white flash on each hex, fading to zero.
var _flashes: Dictionary[Vector2i, float] = {}


func show_world(world: World) -> void:
	_world = world
	_settlement = world.current
	_map = world.map
	_flashes.clear()
	_revealed_count = 0
	_settlement.land.gathered.connect(_flash.bind(GATHER_FLASH))
	_settlement.mining.produced.connect(_flash.bind(CLICK_FLASH))
	_settlement.production.produced.connect(_flash.bind(CLICK_FLASH))
	world.exploration.explored.connect(_flash.bind(GATHER_FLASH))
	world.sky.collected.connect(_flash.bind(GATHER_FLASH))


## Shows that a click on a hex did something.
func flash_click(hex: Vector2i) -> void:
	_flash(hex, CLICK_FLASH)


func clear_hover() -> void:
	_mouse_position = null
	_set_hovered(null)


## The area the visible part of the map takes up.
func get_revealed_rect() -> Rect2:
	var rect := Rect2(HexMath.to_pixel(_settlement.buildings.center, hex_size), Vector2.ZERO)
	for hex in _map.revealed:
		rect = rect.expand(HexMath.to_pixel(hex, hex_size))
	return rect


func _process(delta: float) -> void:
	for hex in _flashes.keys():
		_flashes[hex] -= delta * GATHER_FLASH / FLASH_SECONDS
		if _flashes[hex] <= 0.0:
			_flashes.erase(hex)
	if _map.revealed.size() != _revealed_count:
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
	if _world == null:
		return
	for hex in _fog_hexes:
		_draw_hex(hex, 0.95, FOG)
	for hex in _map.revealed:
		_draw_land(hex)
	for tile in _settlement.land.tiles:
		_draw_tile_layer(tile)
	for hex in reached_hexes:
		_draw_hex(hex, 0.86, IN_REACH, false)
	_draw_camp_boundary()
	_draw_roads()
	for hex in _map.deposits:
		_draw_deposit(hex)
	for building in _settlement.buildings.get_all():
		_draw_building_instance(building)
	for site in _world.projects.get_sites():
		_draw_project(site)
	for hex in _map.ruins:
		if _map.revealed.has(hex):
			_draw_building(hex, RUINS, "?")
	for hex in _map.landmarks:
		if _map.revealed.has(hex):
			_draw_landmark(hex, _map.landmarks[hex])
	for hex in _map.lasting_roads:
		if _map.revealed.has(hex) and not _map.landmarks.has(hex) and _map.is_ice(hex):
			_draw_hex(hex, 0.9, ICE)
	_draw_routes()
	_draw_carriers()
	_draw_travellers()
	for hex in _world.sky.pieces:
		_draw_star_piece(hex)
	for hex in placeable_hexes:
		_draw_hex(hex, 0.86, PLACEABLE, false)
	for hex in _flashes:
		_draw_hex(hex, 0.95, Color(Color.WHITE, _flashes[hex]))
	if selected_hex != null:
		_draw_hex(selected_hex, 0.97, SELECTED, false)
	if _hovered != null:
		_draw_hex(_hovered, 0.97, HOVER_LINE, false)


func _draw_land(hex: Vector2i) -> void:
	if _map.terrain.mountains.has(hex):
		_draw_mountain(hex)
	elif _map.terrain.water.has(hex):
		_draw_hex(hex, 1.0, WATER)
	else:
		_draw_hex(hex, 0.95, _get_ground_color(hex))
	var tint := CLIMATE_TINTS[_map.terrain.get_climate(hex)]
	if tint.a > 0.0:
		_draw_hex(hex, 0.95, tint)


# Tiles that hold several harvests, such as game, only show when pointed at.
func _draw_tile_layer(tile: TileDef) -> void:
	if tile.capacity > 1:
		return
	for hex in _settlement.land.get_hexes(tile):
		if not _map.revealed.has(hex):
			continue
		match tile.origin:
			TileDef.Origin.PLANTED:
				_draw_planted(tile, hex)
			TileDef.Origin.FORESTS:
				_draw_forest(tile, hex)
			TileDef.Origin.ROCKS, TileDef.Origin.SANDS:
				_draw_heaps(tile, hex)


# A dashed edge means nothing in reach takes care of it, so only clicks make it
# grow.
func _draw_planted(tile: TileDef, hex: Vector2i) -> void:
	var growth := _settlement.land.get_amount(tile, hex)
	if _settlement.land.get_growth_per_second(tile, hex) > 0.0:
		_draw_hex(hex, 0.86, FIELD_EDGE, false)
	else:
		_draw_dashed_hex(hex, 0.86, FIELD_EDGE)
	if growth >= 1.0:
		_draw_hex(hex, 0.74, tile.map_color)
	elif growth > 0.0:
		_draw_hex(hex, 0.68 * growth, SPROUT)


# Better versions have a light ring.
func _draw_building_instance(building: BuildingInstance) -> void:
	var hex := building.position
	var definition := building.definition
	var label := definition.map_symbol
	var color := definition.map_color
	if definition.is_mine():
		var deposit := _settlement.mining.get_deposit(building)
		label = _get_symbol(deposit)
		color = _get_color(deposit)
	_draw_building(hex, color,
			label + (str(building.worker_count) if definition.has_workers() else ""))
	if definition.tier > 1:
		_draw_hex(hex, 0.8, IMPROVED, false)
	if definition.production != null or definition.is_mine():
		_draw_progress(hex, minf(building.progress, 1.0))


# Fills up from the first hex to the last while it is built.
func _draw_project(site: ProjectSite) -> void:
	var hexes := site.get_hexes()
	var done := site.get_progress() * hexes.size()
	for i in hexes.size():
		_draw_hex(hexes[i], 1.0, BUILDING_SITE)
		_draw_hex(hexes[i], clampf(done - i, 0.0, 1.0), site.definition.map_color)
	_draw_label(site.position, site.definition.map_symbol, Color.WHITE)
	if not site.is_finished():
		_draw_progress(site.position, site.get_progress())


func _draw_deposit(hex: Vector2i) -> void:
	if _settlement.buildings.get_at(hex) != null:
		return
	if _map.is_unexplored_cave(hex):
		_draw_cave(hex, "?", Color.WHITE)
	elif _map.explored_caves.has(hex):
		var deposit := _map.deposits[hex]
		_draw_cave(hex, _get_symbol(deposit), _get_color(deposit).lightened(0.3))


static func _get_symbol(deposit: ResourceDef) -> String:
	return deposit.display_name.left(2) if deposit.map_symbol.is_empty() else deposit.map_symbol


static func _get_color(deposit: ResourceDef) -> Color:
	return MOUNTAIN.lightened(0.2) if deposit.map_color == Color.WHITE else deposit.map_color


# Three plain triangles, small enough to leave the soil visible around them.
func _draw_forest(tile: TileDef, hex: Vector2i) -> void:
	var color := TREE if _settlement.land.get_gatherers(tile, hex).is_empty() else TREE_IN_REACH
	var tree_size := hex_size * lerpf(0.12, 0.36, _settlement.land.get_amount(tile, hex))
	for offset: Vector2 in [Vector2(0.0, -0.36), Vector2(-0.34, 0.24), Vector2(0.34, 0.24)]:
		var center := HexMath.to_pixel(hex, hex_size) + offset * hex_size
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0.0, -1.0) * tree_size,
			center + Vector2(0.8, 0.7) * tree_size,
			center + Vector2(-0.8, 0.7) * tree_size,
		]), color)


# Three heaps that get smaller as they are taken.
func _draw_heaps(tile: TileDef, hex: Vector2i) -> void:
	var color := tile.map_color if _settlement.land.get_gatherers(tile, hex).is_empty() \
			else tile.map_color.lightened(0.6)
	var radius := hex_size * lerpf(0.06, 0.18, _settlement.land.get_amount(tile, hex))
	for offset: Vector2 in [Vector2(-0.3, 0.16), Vector2(0.28, 0.22), Vector2(0.02, -0.26)]:
		draw_circle(HexMath.to_pixel(hex, hex_size) + offset * hex_size, radius, color)


func _draw_mountain(hex: Vector2i) -> void:
	_draw_hex(hex, 0.95, MOUNTAIN)
	var center := HexMath.to_pixel(hex, hex_size)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -0.6) * hex_size,
		center + Vector2(0.6, 0.45) * hex_size,
		center + Vector2(-0.6, 0.45) * hex_size,
	]), PEAK)


func _get_ground_color(hex: Vector2i) -> Color:
	match _map.terrain.ground.get(hex, TerrainMap.Ground.SOIL):
		TerrainMap.Ground.ROCK:
			return ROCK_GROUND
		TerrainMap.Ground.SAND:
			return SAND_GROUND
		_:
			return SOIL_COLORS[_map.terrain.soil[hex]]


# A bright double ring, so a landmark stands out from everything else. A crater
# also shows as a cave inside it.
func _draw_landmark(hex: Vector2i, landmark: LandmarkDef) -> void:
	_draw_hex(hex, 0.96, landmark.map_color, false)
	_draw_hex(hex, 0.84, landmark.map_color, false)
	if landmark.effect != LandmarkDef.Effect.DEPOSIT:
		draw_circle(HexMath.to_pixel(hex, hex_size), hex_size * 0.42, Color(Color.BLACK, 0.45))
		_draw_label(hex, landmark.map_symbol, landmark.map_color.lightened(0.4))


func _draw_cave(hex: Vector2i, label: String, label_color: Color) -> void:
	draw_circle(HexMath.to_pixel(hex, hex_size), hex_size * 0.48, CAVE)
	_draw_label(hex, label, label_color)


# A bar along the bottom that fills up as the next product gets made.
func _draw_progress(hex: Vector2i, progress: float) -> void:
	var bar := Rect2(HexMath.to_pixel(hex, hex_size) + Vector2(-0.5, 0.42) * hex_size,
			Vector2(1.0, 0.16) * hex_size)
	draw_rect(bar, Color(Color.BLACK, 0.5))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), PROGRESS)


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
	return hex if _map.revealed.has(hex) else null


func _update_fog() -> void:
	_revealed_count = _map.revealed.size()
	_fog_hexes.clear()
	for hex in _map.revealed:
		for neighbor in HexMath.neighbors(hex):
			if _map.terrain.has_hex(neighbor) and not _map.revealed.has(neighbor):
				_fog_hexes[neighbor] = true


func _set_hovered(hex: Variant) -> void:
	if hex == _hovered:
		return
	_hovered = hex
	hover_changed.emit(hex)


func _flash(hex: Vector2i, opacity: float) -> void:
	_flashes[hex] = maxf(opacity, _flashes.get(hex, 0.0))


# Roads join each other and whatever buildings they lead to. Unworn ways
# aren't drawn: they are just people walking across the land, or wading.
func _draw_roads() -> void:
	var width := hex_size * 0.22
	for hex in _settlement.roads.roads:
		if not _map.revealed.has(hex) \
				or (_map.is_open_water(hex) and not _settlement.ways.has_bridges()):
			continue
		var center := HexMath.to_pixel(hex, hex_size)
		draw_circle(center, width * 0.5, ROAD)
		for neighbor in HexMath.neighbors(hex):
			if _settlement.roads.roads.has(neighbor) or _settlement.ways.is_road_end(neighbor):
				draw_line(center, (center + HexMath.to_pixel(neighbor, hex_size)) * 0.5, ROAD, width)


func _draw_camp_boundary() -> void:
	var town_hexes: Dictionary[Vector2i, bool] = {}
	for hex in _map.revealed:
		if _settlement.buildings.is_town(hex):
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


# A thin line from each gathering building to the craft building it supplies.
func _draw_routes() -> void:
	for building in _settlement.buildings.get_all():
		var target := _settlement.ways.get_target(building.position)
		if target != WorldMap.NOWHERE:
			draw_dashed_line(HexMath.to_pixel(building.position, hex_size),
					HexMath.to_pixel(target, hex_size), ROUTE, hex_size * 0.07, hex_size * 0.25)


# Travellers stand at the edge of the markets, as many as there are stalls.
func _draw_travellers() -> void:
	var left := _world.visits.here.size()
	for building in _settlement.buildings.get_all():
		for stall in mini(building.definition.stalls, left):
			left -= 1
			var spot := HexMath.to_pixel(building.position, hex_size) \
					+ Vector2(0.7, -0.3 + 0.45 * stall) * hex_size
			draw_circle(spot, hex_size * 0.2, CARRIER_EDGE)
			draw_circle(spot, hex_size * 0.15, TRAVELLER)


func _draw_star_piece(hex: Vector2i) -> void:
	var center := HexMath.to_pixel(hex, hex_size)
	draw_circle(center, hex_size * 0.5, Color(STAR_PIECE, 0.35))
	draw_circle(center, hex_size * 0.22, STAR_PIECE)


func _draw_carriers() -> void:
	for building in _settlement.buildings.get_all():
		if not building.needs_carrier():
			continue
		var along := _settlement.carriers.get_progress(building.position)
		var hexes := _settlement.carriers.get_way(building.position).hexes
		if along < 0.0 or hexes.size() < 2:
			continue
		var position := (hexes.size() - 1) * along
		var step := mini(floori(position), hexes.size() - 2)
		var point := HexMath.to_pixel(hexes[step], hex_size).lerp(
				HexMath.to_pixel(hexes[step + 1], hex_size), position - step)
		draw_circle(point, hex_size * 0.16, CARRIER_EDGE)
		draw_circle(point, hex_size * 0.11, CARRIER)
