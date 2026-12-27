class_name TestSpeed extends HBoxContainer
## Lets whoever tests the game run it faster or skip ahead. Only in debug builds,
## so players never see it.

signal break_taken(hours: float)

const SPEEDS: Array[int] = [1, 5, 20, 100]
const BREAKS: Array[int] = [1, 8, 24]
## Longer steps would change the outcome: workers wait for the next step.
const LONGEST_STEP := 0.2
## Keeps the picture moving when the game can't keep up with the speed.
const MOST_WORK_MSEC := 8

var speed := 1.0


func _ready() -> void:
	visible = OS.is_debug_build()
	var speeds := ButtonGroup.new()
	for choice in SPEEDS:
		var button := _add_button("%d×" % choice, "Test: run the game at this speed")
		button.toggle_mode = true
		button.button_group = speeds
		button.button_pressed = choice == 1
		button.pressed.connect(func() -> void: speed = choice)
	for hours in BREAKS:
		var button := _add_button("+%d h" % hours, "Test: as if the game had been closed")
		button.pressed.connect(break_taken.emit.bind(float(hours)))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 8)


## Moves the world on by [param delta] seconds times the speed.
func tick(world: World, delta: float) -> void:
	var left := delta * speed
	var started := Time.get_ticks_msec()
	while left > 0.0 and Time.get_ticks_msec() - started < MOST_WORK_MSEC:
		var step := minf(left, LONGEST_STEP)
		world.tick(step)
		left -= step


func _add_button(text: String, tooltip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	add_child(button)
	return button
