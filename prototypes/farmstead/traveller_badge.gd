class_name TravellerBadge extends Button
## A small mark in the corner of the map while travellers are at the market. Only
## tells; it never covers the map or asks for anything.

const SIZE := 44.0
const COLOR := Color("c58cff")


func _init() -> void:
	visible = false
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(SIZE, SIZE)
	add_theme_font_size_override("font_size", 18)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("3a2f4a") if state == &"normal" else Color("55446e")
		style.border_color = COLOR
		style.set_border_width_all(2)
		style.set_corner_radius_all(roundi(SIZE * 0.5))
		add_theme_stylebox_override(state, style)
	add_theme_color_override("font_color", COLOR)


func refresh(world: World) -> void:
	var count := world.visits.get_visits_in(world.current.region).size()
	visible = count > 0
	text = str(count)
	tooltip_text = "%s at the market. Click to go there." % (
			"A traveller is" if count == 1 else "%d travellers are" % count)


## Puts it into the lower right corner of the free part of the map.
func place(corner: Vector2) -> void:
	position = corner - Vector2.ONE * (SIZE + 12.0)
