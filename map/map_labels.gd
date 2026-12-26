class_name MapLabels extends HexLabels
## Names, workers and progress over the map. Only for what the player points at or
## has selected, or for everything while the key for it is held, so the map stays
## quiet. Drawn flat, always at the same size.

const ROUTE := Color(1.0, 1.0, 1.0, 0.6)
var _world: World
var _settlement: Settlement


func show_world(world: World) -> void:
	_world = world
	_settlement = world.current


func _draw_all() -> void:
	if _world == null:
		return
	_draw_labels(_is_pointed_at)
	if Input.is_action_pressed(&"map_labels"):
		_draw_labels(func(_hex: Vector2i) -> bool: return true)
	for site in _world.projects.get_sites_in(_settlement.region):
		if not site.is_finished():
			_draw_project(site)
	for hex in _settlement.map.deposits:
		if _settlement.map.is_unexplored_cave(hex):
			_draw_label(hex, "?")


# Names everything that stands on hexes for which [param is_wanted] is true.
func _draw_labels(is_wanted: Callable) -> void:
	for building in _settlement.buildings.get_all():
		if is_wanted.call(building.position):
			_draw_route(building.position)
			_draw_building(building)
	for site in _world.projects.get_sites_in(_settlement.region):
		if site.get_hexes().any(is_wanted):
			_draw_project(site)
	for hex in _settlement.map.deposits:
		if _settlement.map.explored_caves.has(hex) and _settlement.buildings.get_at(hex) == null \
				and is_wanted.call(hex):
			_draw_label(hex, _settlement.map.deposits[hex].display_name)
	for hex in _settlement.map.landmarks:
		if _settlement.map.revealed.has(hex) and is_wanted.call(hex):
			_draw_label(hex, _settlement.map.landmarks[hex].display_name)


func _draw_building(building: BuildingInstance) -> void:
	var definition := building.definition
	var text := definition.display_name
	if definition.is_mine():
		text = "%s, %s" % [text, _settlement.mining.get_deposit(building).display_name.to_lower()]
	if definition.has_workers():
		text += "  %d" % building.worker_count
	_draw_label(building.position, text, minf(building.progress, 1.0)
			if definition.production != null or definition.is_mine() else -1.0)


func _draw_project(site: ProjectSite) -> void:
	_draw_label(site.position, site.definition.display_name,
			-1.0 if site.is_finished() else site.get_progress())


# A line from a building to the one it supplies.
func _draw_route(hex: Vector2i) -> void:
	var target := _settlement.ways.get_target(hex)
	if target != RegionMap.NOWHERE:
		draw_dashed_line(_camera.get_screen_point(HexMath.to_pixel(hex, 1.0)),
				_camera.get_screen_point(HexMath.to_pixel(target, 1.0)), ROUTE, 2.0, 7.0)
