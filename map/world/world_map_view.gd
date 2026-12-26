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
## Regions that scouts can go to.
var open_hexes: Array[Vector2i] = []:
	set(value):
		if value != open_hexes:
			open_hexes = value
			_markers.placeable = value

var _world: World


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
	camera.bounds = _get_rect_around(world.map.regions.keys())


func _has_hex(hex: Vector2i) -> bool:
	return _world.map.regions.has(hex)
