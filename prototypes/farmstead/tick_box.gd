class_name TickBox extends CheckBox
## A tick with a text that wraps, and a box that can be seen on dark panels even while
## it is empty.

const EMPTY_COLOR := Color(1.0, 1.0, 1.0, 0.55)


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# Drawn over the icon of the theme, which is nearly black.
func _draw() -> void:
	if button_pressed:
		return
	var icon := get_theme_icon(&"unchecked")
	var style := get_theme_stylebox(&"normal")
	var corner := Vector2(style.content_margin_left, (size.y - icon.get_height()) / 2.0)
	draw_rect(Rect2(corner, icon.get_size()).grow(-1.0), EMPTY_COLOR, false, 1.5)
