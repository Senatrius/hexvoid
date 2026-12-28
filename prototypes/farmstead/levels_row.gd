class_name LevelsRow extends VBoxContainer
## One line of [LevelsSection]: buildings that are paid with the same goods.

signal bought
## The player wants these goods left alone when everything is improved, or not any more.
signal kept(is_kept: bool)

var _tick := CheckBox.new()
var _button := Button.new()


func _init() -> void:
	add_theme_constant_override("separation", 2)
	for control: Button in [_tick, _button]:
		control.focus_mode = Control.FOCUS_NONE
		control.add_theme_font_size_override("font_size", 13)
		add_child(control)
	_tick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tick.tooltip_text = "Untick to leave these out of \"Improve all\" and save up"
	_tick.toggled.connect(func(is_on: bool) -> void: kept.emit(not is_on))
	_button.pressed.connect(bought.emit)


func refresh(group: BuildingUpgrades.Group, plan: BuildingUpgrades.GroupPlan, is_kept: bool,
		upgrades: BuildingUpgrades) -> void:
	_tick.set_pressed_no_signal(not is_kept)
	_tick.text = "%s, %s" % [_describe_buildings(group.buildings),
			_describe_levels(group.buildings)]
	_button.disabled = plan.level_count == 0
	_button.text = "+%d for %s" % [plan.level_count, CostText.cost(plan.cost)] \
			if plan.level_count > 0 else "Next: %s" % CostText.cost(
			_get_cheapest(group.buildings, upgrades))


# "Estate 5, Farmstead 2".
static func _describe_buildings(buildings: Array[BuildingInstance]) -> String:
	var counts: Dictionary[String, int] = {}
	for building in buildings:
		var building_name := building.definition.display_name
		counts[building_name] = counts.get(building_name, 0) + 1
	var parts: Array[String] = []
	for building_name in counts:
		parts.append(building_name if counts[building_name] == 1 \
				else "%s %d" % [building_name, counts[building_name]])
	return ", ".join(parts)


static func _describe_levels(buildings: Array[BuildingInstance]) -> String:
	var levels := buildings.map(func(building: BuildingInstance) -> int: return building.level)
	return "level %d" % levels.min() if levels.min() == levels.max() \
			else "levels %d to %d" % [levels.min(), levels.max()]


static func _get_cheapest(buildings: Array[BuildingInstance],
		upgrades: BuildingUpgrades) -> Dictionary[ResourceDef, float]:
	var cheapest: Dictionary[ResourceDef, float] = {}
	for building in buildings:
		var cost := upgrades.get_cost(building.level, building)
		if cheapest.is_empty() or Amounts.total(cost) < Amounts.total(cheapest):
			cheapest = cost
	return cheapest
