class_name MapView extends HexView
## Shows the settlement the player looks at in 3D and reports clicks on it. Each layer
## draws one kind of thing. Only reads the game and never changes it.
##
## The light is in map_view.tscn, the colours are in map_style.tres. That file also
## says how each climate changes them.

const GATHER_FLASH := 0.6
const CLICK_FLASH := 0.25
## How far shadows reach, in distances from the camera to the middle of the view.
## Closer to what can be seen makes them finer.
const SHADOW_REACH := 1.7

@export var style: MapStyle

## Hexes shown as valid spots for whatever is being placed.
var placeable_hexes: Array[Vector2i] = []:
	set(value):
		if value != placeable_hexes:
			placeable_hexes = value
			_markers.placeable = value
## Hexes marked as affected by the building being placed or inspected.
var reached_hexes: Array[Vector2i] = []:
	set(value):
		if value != reached_hexes:
			reached_hexes = value
			_markers.reached = value
## The building shown in the side panel.
var selected_hex: Variant = null: # Vector2i, or null.
	set(value):
		if value != selected_hex:
			selected_hex = value
			_markers.selected = value
			_labels.selected = value

var _map: RegionMap
# To the settlement on screen.
var _connections := Connections.new()

var _climate_light := ClimateLight.new()

@onready var _sun: DirectionalLight3D = %Sun
@onready var _environment: WorldEnvironment = $Environment


func _ready() -> void:
	_setup_layers(ModelLibrary.new(style), style)
	add_child(_climate_light)
	_climate_light.setup(style, _sun, _environment.environment)


## Call again when the player looks at another settlement.
func show_world(world: World) -> void:
	_map = world.current.map
	for layer in _get_layers():
		layer.show_world(world)
	_labels.show_world(world)
	var settlement := world.current
	_connections.clear()
	for gathered: Signal in [settlement.land.gathered, settlement.exploration.explored,
			world.sky.collected]:
		_connections.add(gathered, _markers.flash.bind(GATHER_FLASH))
	for made: Signal in [settlement.mining.produced, settlement.production.produced]:
		_connections.add(made, _markers.flash.bind(CLICK_FLASH))


## Shows that a click on a hex did something.
func flash_click(hex: Vector2i) -> void:
	_markers.flash(hex, CLICK_FLASH)


## The area the visible part of the map takes up.
func get_revealed_rect() -> Rect2:
	return _get_rect_around(_map.revealed.keys())


func get_climates(hex: Vector2i) -> Array[TerrainMap.Climate]:
	return [_map.terrain.get_climate(hex)] if _has_hex(hex) \
			else [] as Array[TerrainMap.Climate]


func _has_hex(hex: Vector2i) -> bool:
	return _map.revealed.has(hex)


func _process(delta: float) -> void:
	super(delta)
	# The light is shared with the map of the world, so whichever is shown counts.
	var seen_from := get_viewport().get_camera_3d() as MapCamera
	if seen_from != null:
		_sun.directional_shadow_max_distance = seen_from.distance * SHADOW_REACH
		var view := seen_from.get_parent() as HexView
		if view != null and _map != null:
			_climate_light.follow(view, _map, delta)
