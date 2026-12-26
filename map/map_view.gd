class_name MapView extends Node3D
## Shows a [World] in 3D and reports clicks on it. Each layer draws one kind of
## thing. Only reads the game and never changes it.
##
## The light is in map_view.tscn, the colours are in map_style.tres.

signal hex_clicked(hex: Vector2i)
signal hex_right_clicked(hex: Vector2i)
## The hex under the mouse changed. Null when the mouse left the land.
signal hover_changed(hex: Variant)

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
var _hovered: Variant = null # Vector2i, or null when the mouse is off the land.
# Mouse position on screen, or null when it is over a panel. The map moves under
# a still mouse, so the hovered hex has to be looked up again all the time.
var _mouse_position: Variant = null

@onready var camera: MapCamera = %Camera
@onready var _sun: DirectionalLight3D = %Sun
@onready var _markers: MarkerLayer = %Markers
@onready var _labels: MapLabels = %Labels


func _ready() -> void:
	var library := ModelLibrary.new(style)
	for layer in _get_layers():
		layer.setup(library, style)
	_labels.setup(camera)


func show_world(world: World) -> void:
	_map = world.current.map
	for layer in _get_layers():
		layer.show_world(world)
	_labels.show_world(world)
	var settlement := world.current
	settlement.land.gathered.connect(_markers.flash.bind(GATHER_FLASH))
	settlement.mining.produced.connect(_markers.flash.bind(CLICK_FLASH))
	settlement.production.produced.connect(_markers.flash.bind(CLICK_FLASH))
	world.current.exploration.explored.connect(_markers.flash.bind(GATHER_FLASH))
	world.sky.collected.connect(_markers.flash.bind(GATHER_FLASH))


## Shows that a click on a hex did something.
func flash_click(hex: Vector2i) -> void:
	_markers.flash(hex, CLICK_FLASH)


func clear_hover() -> void:
	_mouse_position = null
	_set_hovered(null)


## The area the visible part of the map takes up.
func get_revealed_rect() -> Rect2:
	var rect := Rect2()
	for hex in _map.revealed:
		var point := HexMath.to_pixel(hex, 1.0)
		rect = Rect2(point, Vector2.ZERO) if rect == Rect2() else rect.expand(point)
	return rect


## Shows a hex at a point of the screen.
func show_hex_at(hex: Vector2i, screen_point: Vector2) -> void:
	camera.show_at(HexMath.to_pixel(hex, 1.0), screen_point)


func set_controls(are_on: bool) -> void:
	camera.set_process(are_on)
	camera.set_process_unhandled_input(are_on)


func _process(_delta: float) -> void:
	_sun.directional_shadow_max_distance = camera.distance * SHADOW_REACH
	if _mouse_position != null:
		_set_hovered(_get_hex_at(_mouse_position))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_position = event.position
		_set_hovered(_get_hex_at(event.position))
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var hex: Variant = _get_hex_at(event.position)
		if hex == null:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			hex_clicked.emit(hex)
		else:
			hex_right_clicked.emit(hex)
		get_viewport().set_input_as_handled()


func _get_layers() -> Array[MapLayer]:
	var layers: Array[MapLayer] = []
	for child in get_children():
		if child is MapLayer:
			layers.append(child)
	return layers


## The visible hex at a point of the screen, or null.
func _get_hex_at(screen_point: Vector2) -> Variant:
	var hex := HexMath.from_pixel(camera.get_map_point(screen_point), 1.0)
	return hex if _map.revealed.has(hex) else null


func _set_hovered(hex: Variant) -> void:
	if hex == _hovered:
		return
	_hovered = hex
	_markers.hovered = hex
	_labels.hovered = hex
	hover_changed.emit(hex)
