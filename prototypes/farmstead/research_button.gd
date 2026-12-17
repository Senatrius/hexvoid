class_name ResearchButton
extends Button
## Shows one line of research and buys levels of it when pressed.

var _research: ResearchDefinition


func setup(research: ResearchDefinition, on_bought: Callable) -> void:
	_research = research
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override("font_size", 13)
	pressed.connect(on_bought.bind(research))


## Shows what [param amount] would buy, or the next level if it buys nothing.
func refresh(sim: FarmSim, amount: BuyAmount) -> void:
	var level := sim.get_research_level(_research)
	var levels := str(level) if _research.max_level == 0 \
			else "%d/%d" % [level, _research.max_level]
	var plan := sim.plan_research(_research, amount)
	var price: String
	if _research.max_level > 0 and level >= _research.max_level:
		price = "done"
	elif plan.levels > 0:
		price = "+%d for %s" % [plan.levels, CostText.cost(0, 0, _as_products(plan.cost))]
	else:
		price = CostText.cost(0, 0, {_research.paid_with: sim.get_research_cost(_research)})
	text = "%s %s (%s)\n%s" % [_research.display_name, levels, price, _research.description]
	disabled = plan.levels == 0


func _as_products(cost: Dictionary) -> Dictionary[CraftBuildingDefinition, int]:
	var result: Dictionary[CraftBuildingDefinition, int] = {}
	result.assign(cost)
	return result
