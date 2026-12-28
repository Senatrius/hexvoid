class_name WorldMapView extends HexView
## Shows the map of the world in 3D and reports clicks on it. Uses the light and
## the colours of [MapView], so both always look alike.

const START_DISTANCE := 26.0

## The region described in the side panel.
var selected_hex: Variant = null: # Vector2i, or null.
	set(value):
		selected_hex = value
		_markers.selected = value
		_labels.selected = value
## The way to the selected region, if somebody could go there.
var way: Array[Vector2i] = []:
	set(value):
		if value != way:
			way = value
			_markers.placeable = value

var _world: World
var _connections := Connections.new()


## Takes over how [param map_view] looks at the land.
func setup(map_view: MapView) -> void:
	_setup_layers(ModelLibrary.new(map_view.style), map_view.style)
	camera.fov = map_view.camera.fov
	camera.angle = map_view.camera.angle
	camera.distance = START_DISTANCE
	set_shown(false)


func show_world(world: World) -> void:
	_world = world
	for layer in _get_layers():
		layer.show_world(world)
	_labels.show_world(world)
	_connections.clear()
	_connections.add(world.scouting.returned,
			func(_region: WorldRegion, _count: int) -> void: _update_bounds())
	_connections.add(world.explorers.moved, _update_bounds)
	_update_bounds()


func get_climates(hex: Vector2i) -> Array[TerrainMap.Climate]:
	return _world.map.regions[hex].kind.climates if _has_hex(hex) \
			else [] as Array[TerrainMap.Climate]


func _has_hex(hex: Vector2i) -> bool:
	return _world.map.regions.has(hex) and _world.map.regions[hex].is_seen


func _update_bounds() -> void:
	camera.bounds = _get_rect_around(_world.map.regions.keys().filter(_has_hex))
