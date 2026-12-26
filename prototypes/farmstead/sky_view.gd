class_name SkyView extends Control
## What happens in the sky, between the map and the panels: a tint while something
## lasts, a star to click while one falls, and a small line in the corner that says
## what it is. Never covers the map with text.

signal star_clicked

const STAR_SIZE := 56.0
const STAR_COLOR := Color("fff3b0")
const TAIL := 5
const TAIL_STEP := 14.0

var _tint := ColorRect.new()
var _star := Control.new()
var _label := Label.new()
var _world: World
# The part of the screen between the panels.
var _free := Rect2()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tint)
	_star.custom_minimum_size = Vector2.ONE * STAR_SIZE
	_star.size = _star.custom_minimum_size
	_star.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_star.draw.connect(_draw_star)
	_star.gui_input.connect(_on_star_input)
	add_child(_star)
	_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)


func show_world(world: World) -> void:
	_world = world


func set_free_area(area: Rect2) -> void:
	_free = area


func _process(_delta: float) -> void:
	var event: SkyEventDef = null if _world == null else _world.sky.current
	_tint.visible = event != null and event.sky_tint.a > 0.0
	_star.visible = event != null and event.kind == SkyEventDef.Kind.CATCH
	_label.visible = event != null
	if event == null:
		return
	_tint.color = event.sky_tint
	var seconds := ceili(_world.sky.seconds_left)
	_label.text = "%s  %d:%02d" % [event.display_name, seconds / 60, seconds % 60]
	_label.tooltip_text = event.description
	_label.reset_size()
	_label.position = Vector2(_free.position.x + 12.0, _free.end.y - _label.size.y - 12.0)
	if _star.visible:
		_star.position = _get_star_point() - _star.size * 0.5
		_star.queue_redraw()


# From the upper left to the lower right of the free part of the map.
func _get_star_point() -> Vector2:
	var progress := _world.sky.get_progress()
	return _free.position + _free.size * Vector2(0.05 + 0.9 * progress, 0.15 + 0.5 * progress)


func _draw_star() -> void:
	var center := _star.size * 0.5
	var back := -(_free.size * Vector2(0.9, 0.5)).normalized()
	for i in range(TAIL, 0, -1):
		_star.draw_circle(center + back * TAIL_STEP * i, 9.0 - 1.4 * i,
				Color(STAR_COLOR, 0.5 - 0.08 * i))
	_star.draw_circle(center, 11.0, STAR_COLOR)


func _on_star_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		star_clicked.emit()
		_star.accept_event()
