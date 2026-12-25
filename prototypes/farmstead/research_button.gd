class_name ResearchButton extends Button
## Shows one line of research and buys levels of it when pressed.

var _research: ResearchDef


func setup(research: ResearchDef, on_bought: Callable) -> void:
	_research = research
	focus_mode = Control.FOCUS_NONE
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_theme_font_size_override("font_size", 13)
	pressed.connect(on_bought.bind(research))


## Shows what [param amount] would buy, or the next level if it buys nothing.
func refresh(world: World, amount: BuyAmount) -> void:
	var level := world.research.get_level(_research)
	var levels := str(level) if _research.max_level == 0 else "%d/%d" % [level, _research.max_level]
	var plan := world.research.plan(_research, amount, world.current.storage)
	var price := CostText.cost(world.research.get_cost(level, _research))
	if world.research.is_finished(_research):
		price = "done"
	elif plan.levels > 0:
		price = "+%d for %s" % [plan.levels, CostText.cost(plan.cost)]
	text = "%s %s (%s)\n%s" % [_research.display_name, levels, price, _research.description]
	disabled = plan.levels == 0
