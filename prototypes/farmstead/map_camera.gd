class_name MapCamera
extends Camera2D
## Moves the view over the map: WASD, arrow keys or dragging with the middle
## mouse button to move, the wheel to zoom.

@export var keyboard_speed := 900.0
@export var min_zoom := 0.4
@export var max_zoom := 2.0
## How much one step of the wheel zooms.
@export var zoom_step := 1.15

## The view's center can't leave this area, so the map can't get lost.
var bounds := Rect2():
	set(value):
		bounds = value
		_move_to(position)


func _process(delta: float) -> void:
	# Arrow keys belong to an open menu, such as a dropdown in the panels.
	if _is_menu_open():
		return
	var direction := Input.get_vector(
			&"camera_left", &"camera_right", &"camera_up", &"camera_down")
	if direction != Vector2.ZERO:
		# Dividing by zoom keeps the speed on screen the same at every zoom.
		_move_to(position + direction * keyboard_speed * delta / zoom.x)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		_move_to(position - event.relative / zoom.x)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(event.position, zoom.x * zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(event.position, zoom.x / zoom_step)


## Zooms so that whatever is under [param screen_point] stays there.
func zoom_at(screen_point: Vector2, new_zoom: float) -> void:
	var from_center := screen_point - get_viewport_rect().size * 0.5
	var map_point := position + from_center / zoom.x
	zoom = Vector2.ONE * clampf(new_zoom, min_zoom, max_zoom)
	_move_to(map_point - from_center / zoom.x)


## Shows [param map_point] at [param screen_point].
func show_at(map_point: Vector2, screen_point: Vector2) -> void:
	_move_to(map_point - (screen_point - get_viewport_rect().size * 0.5) / zoom.x)


func _move_to(point: Vector2) -> void:
	position = point.clamp(bounds.position, bounds.end)
	# Without this the view would follow one frame late.
	force_update_scroll()


func _is_menu_open() -> bool:
	return get_viewport().get_embedded_subwindows().any(
			func(window: Window) -> bool: return window.visible and window is Popup)
