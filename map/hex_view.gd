class_name HexView extends Node3D
## A map of hexes in 3D that the mouse can point at and click on. Which hexes there
## are is up to the view that extends this.

signal hex_clicked(hex: Vector2i)
signal hex_right_clicked(hex: Vector2i)
## The hex under the mouse changed. Null when the mouse left the land.
signal hover_changed(hex: Variant)

var _hovered: Variant = null # Vector2i, or null when the mouse is off the land.
# Mouse position on screen, or null when it is over a panel. The map moves under
# a still mouse, so the hovered hex has to be looked up again all the time.
var _mouse_position: Variant = null

@onready var camera: MapCamera = %Camera
@onready var _markers: MarkerLayer = %Markers
@onready var _labels: HexLabels = %Labels


func clear_hover() -> void:
	_mouse_position = null
	_set_hovered(null)


## Shows a hex at a point of the screen.
func show_hex_at(hex: Vector2i, screen_point: Vector2) -> void:
	camera.show_at(HexMath.to_pixel(hex, 1.0), screen_point)


func set_controls(are_on: bool) -> void:
	camera.set_process(are_on)
	camera.set_process_unhandled_input(are_on)


## Shows or hides everything on it and hands over the camera. The light stays, so
## another view can use it.
func set_shown(is_shown: bool) -> void:
	for layer in _get_layers():
		layer.visible = is_shown
	_labels.visible = is_shown
	set_controls(is_shown)
	set_process_unhandled_input(is_shown)
	clear_hover()
	if is_shown:
		camera.make_current()


## The climates on a hex, for the light. None where there is no land or nobody has
## seen it. Overridden by each view.
func get_climates(_hex: Vector2i) -> Array[TerrainMap.Climate]:
	return []


## Whether there is anything to point at. Overridden by each view.
func _has_hex(_hex: Vector2i) -> bool:
	return false


func _process(_delta: float) -> void:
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


func _setup_layers(library: ModelLibrary, style: MapStyle) -> void:
	for layer in _get_layers():
		layer.setup(library, style)
	_labels.setup(camera)


func _get_layers() -> Array[MapLayer]:
	var layers: Array[MapLayer] = []
	for child in get_children():
		if child is MapLayer:
			layers.append(child)
	return layers


## The hex at a point of the screen, or null.
func _get_hex_at(screen_point: Vector2) -> Variant:
	var hex := HexMath.from_pixel(camera.get_map_point(screen_point), 1.0)
	return hex if _has_hex(hex) else null


func _set_hovered(hex: Variant) -> void:
	if hex == _hovered:
		return
	_hovered = hex
	_markers.hovered = hex
	_labels.hovered = hex
	hover_changed.emit(hex)


static func _get_rect_around(hexes: Array[Vector2i]) -> Rect2:
	var rect := Rect2()
	for hex in hexes:
		var point := HexMath.to_pixel(hex, 1.0)
		rect = Rect2(point, Vector2.ZERO) if rect == Rect2() else rect.expand(point)
	return rect
