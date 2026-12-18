class_name DiscoveryOverview
extends VBoxContainer
## Discoveries that can be made now, and below them the ones already made.

## The player wants to make this discovery.
signal chosen(discovery: DiscoveryDefinition)

var _buttons: Dictionary[DiscoveryDefinition, Button] = {}
var _made_label := Label.new()


func setup(discoveries: Array[DiscoveryDefinition]) -> void:
	for discovery in discoveries:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(chosen.emit.bind(discovery))
		add_child(button)
		_buttons[discovery] = button
	_made_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_made_label.add_theme_font_size_override("font_size", 13)
	_made_label.modulate = Color(1.0, 1.0, 1.0, 0.6)
	add_child(_made_label)


## [param describe_cost] turns a cost by ingredient into text.
func refresh(sim: FarmSim, describe_cost: Callable) -> void:
	var made := PackedStringArray()
	for discovery in _buttons:
		var button := _buttons[discovery]
		button.visible = sim.is_discovery_available(discovery)
		if sim.is_discovered(discovery):
			made.append(discovery.display_name)
		if button.visible:
			button.text = "%s (%s)\n%s" % [discovery.display_name,
					describe_cost.call(sim.get_discovery_cost(discovery)), discovery.description]
			button.disabled = not sim.can_discover(discovery)
	_made_label.visible = not made.is_empty()
	_made_label.text = "Made: " + ", ".join(made)
