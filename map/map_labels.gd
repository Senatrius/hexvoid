class_name MapLabels extends Control
## Names, workers and progress over the map. Only for what the player points at or
## has selected, or for everything while the key for it is held, so the map stays
## quiet. Drawn flat, always at the same size.

const FONT_SIZE := 14
const PADDING := Vector2(7.0, 3.0)
const BACK := Color(0.1, 0.12, 0.14, 0.72)
const ROUTE := Color(1.0, 1.0, 1.0, 0.6)
const BAR_SIZE := Vector2(54.0, 5.0)
const BAR := Color("ffd98a")
## How high above the ground a label floats.
const HEIGHT := 1.15

var hovered: Variant = null # Vector2i, or null.
var selected: Variant = null # Vector2i, or null.

var _world: World
var _settlement: Settlement
var _camera: MapCamera
# Where there is a label already in this frame.
var _taken: Array[Rect2] = []


func setup(camera: MapCamera) -> void:
	_camera = camera


func show_world(world: World) -> void:
	_world = world
	_settlement = world.current


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _world == null:
		return
	_taken.clear()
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


func _is_pointed_at(hex: Vector2i) -> bool:
	return hex == hovered or hex == selected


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


## Left out where it would cover another one. [param progress] below zero means there is none to show.
func _draw_label(hex: Vector2i, text: String, progress := -1.0) -> void:
	var font := get_theme_default_font()
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var bottom := _camera.get_screen_point(HexMath.to_pixel(hex, 1.0), HEIGHT)
	var box := Rect2(bottom - Vector2(text_size.x * 0.5, text_size.y) - PADDING,
			text_size + PADDING * 2.0)
	if progress >= 0.0:
		box = box.grow_individual(maxf(BAR_SIZE.x + PADDING.x * 2.0 - box.size.x, 0.0) * 0.5, 0.0,
				maxf(BAR_SIZE.x + PADDING.x * 2.0 - box.size.x, 0.0) * 0.5, BAR_SIZE.y + 2.0)
	if not get_viewport_rect().intersects(box) \
			or _taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
		return
	_taken.append(box)
	draw_rect(box, BACK)
	draw_string(font, Vector2(bottom.x - text_size.x * 0.5,
			box.position.y + PADDING.y + font.get_ascent(FONT_SIZE)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	if progress >= 0.0:
		var bar := Rect2(Vector2(bottom.x - BAR_SIZE.x * 0.5,
				box.end.y - PADDING.y - BAR_SIZE.y), BAR_SIZE)
		draw_rect(bar, Color(Color.WHITE, 0.2))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), BAR)


# A line from a building to the one it supplies.
func _draw_route(hex: Vector2i) -> void:
	var target := _settlement.ways.get_target(hex)
	if target != RegionMap.NOWHERE:
		draw_dashed_line(_camera.get_screen_point(HexMath.to_pixel(hex, 1.0)),
				_camera.get_screen_point(HexMath.to_pixel(target, 1.0)), ROUTE, 2.0, 7.0)
