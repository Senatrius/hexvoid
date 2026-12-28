class_name MapCamera extends Camera3D
## Moves the view over the map: WASD, arrow keys or dragging with the middle
## mouse button to move, the wheel to zoom. Always looks from the same side.

## Hexes per second when zoomed in to a distance of 10.
@export var keyboard_speed := 6.0
@export var min_distance := 9.0
@export var max_distance := 80.0
## How much one step of the wheel zooms.
@export var zoom_step := 1.15
## Straight down is 90.
@export_range(20.0, 89.0) var angle := 50.0

## The point in the middle of the view can't leave this area, so the map can't get
## lost.
var bounds := Rect2():
	set(value):
		bounds = value
		_move_to(_looks_at)

## To the ground in the middle of the view.
var distance := 24.0

# On the ground, in the middle of the view.
var _looks_at := Vector2.ZERO


func _process(delta: float) -> void:
	# Arrow keys belong to an open menu, such as a dropdown in the panels.
	if _is_menu_open():
		return
	var direction := Input.get_vector(
			&"camera_left", &"camera_right", &"camera_up", &"camera_down")
	if direction != Vector2.ZERO:
		# Faster from further away keeps the speed on screen the same.
		_move_to(_looks_at + direction * keyboard_speed * delta * distance / 10.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		_move_to(_looks_at + get_map_point(event.position - event.relative)
				- get_map_point(event.position))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(event.position, distance / zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(event.position, distance * zoom_step)


## Where the ground is in the middle of the view.
func get_middle() -> Vector2:
	return _looks_at


## Where the ground is at a point of the screen.
func get_map_point(screen_point: Vector2) -> Vector2:
	var from := project_ray_origin(screen_point)
	var direction := project_ray_normal(screen_point)
	var hit := from + direction * (from.y / maxf(-direction.y, 0.001))
	return Vector2(hit.x, hit.z)


## Where a point on the ground shows on the screen.
func get_screen_point(map_point: Vector2, height := 0.0) -> Vector2:
	return unproject_position(Vector3(map_point.x, height, map_point.y))


## Zooms so that whatever is under [param screen_point] stays there.
func zoom_at(screen_point: Vector2, new_distance: float) -> void:
	var map_point := get_map_point(screen_point)
	distance = clampf(new_distance, min_distance, max_distance)
	_move_to(_looks_at)
	show_at(map_point, screen_point)


## Shows [param map_point] at [param screen_point].
func show_at(map_point: Vector2, screen_point: Vector2) -> void:
	_move_to(_looks_at + map_point - get_map_point(screen_point))


func _move_to(point: Vector2) -> void:
	_looks_at = point.clamp(bounds.position, bounds.end)
	var tilt := deg_to_rad(angle)
	rotation = Vector3(-tilt, 0.0, 0.0)
	position = Vector3(_looks_at.x, 0.0, _looks_at.y) \
			+ Vector3(0.0, sin(tilt), cos(tilt)) * distance


func _is_menu_open() -> bool:
	return get_viewport().get_embedded_subwindows().any(
			func(window: Window) -> bool: return window.visible and window is Popup)
