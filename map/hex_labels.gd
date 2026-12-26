class_name HexLabels extends Control
## Labels that float over the hexes of a map. Drawn flat, always at the same size.
## What there is to say is up to whatever extends this.

const FONT_SIZE := 14
const PADDING := Vector2(7.0, 3.0)
const BACK := Color(0.1, 0.12, 0.14, 0.72)
const BAR_SIZE := Vector2(54.0, 5.0)
const BAR := Color("ffd98a")
## How high above the ground a label floats.
const HEIGHT := 1.15

var hovered: Variant = null # Vector2i, or null.
var selected: Variant = null # Vector2i, or null.

var _camera: MapCamera
# Where there is a label already in this frame.
var _taken: Array[Rect2] = []


func setup(camera: MapCamera) -> void:
	_camera = camera


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	_taken.clear()
	_draw_all()


## Draws every label, the most important ones first.
func _draw_all() -> void:
	pass


func _is_pointed_at(hex: Vector2i) -> bool:
	return hex == hovered or hex == selected


## Left out where it would cover another one. [param progress] below zero means
## there is none to show.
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
