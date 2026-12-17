class_name ResearchButton
extends Button
## Shows one line of research and buys its next level when pressed.

var _research: ResearchDefinition


func setup(research: ResearchDefinition, on_bought: Callable) -> void:
	_research = research
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override("font_size", 13)
	pressed.connect(on_bought.bind(research))


func refresh(sim: FarmSim) -> void:
	var level := sim.get_research_level(_research)
	var is_done := _research.max_level > 0 and level >= _research.max_level
	var price := "done" if is_done \
			else CostText.cost(0, 0, {_research.paid_with: sim.get_research_cost(_research)})
	var levels := str(level) if _research.max_level == 0 \
			else "%d/%d" % [level, _research.max_level]
	text = "%s %s (%s)\n%s" % [_research.display_name, levels, price, _research.description]
	disabled = not sim.can_buy_research(_research)
