class_name LevelsSection extends VBoxContainer
## The levels of all buildings in one place, one row for each kind of goods that pays
## for them. One press improves a whole row, or every row that is ticked. Buildings that
## grow in place come first, each with a button of its own.

signal all_bought
## Only what is paid with [param resource].
signal group_bought(resource: ResourceDef)
## For a building that grows in place.
signal growth_bought(building: BuildingInstance)

var _settlement: Settlement
var _all_button := Button.new()
# By what pays, made once: a button that is made anew loses the click on it.
var _rows: Dictionary[ResourceDef, LevelsRow] = {}
# The same for buildings that grow in place. There is only one of each kind.
var _growth_buttons: Dictionary[BuildingDef, Button] = {}


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_all_button.focus_mode = Control.FOCUS_NONE
	_all_button.custom_minimum_size.y = 40.0
	_all_button.tooltip_text = "Improves every row that is ticked, by the amount chosen above"
	_all_button.pressed.connect(all_bought.emit)
	add_child(_all_button)


func refresh(settlement: Settlement, text: HexText, groups: Array[BuildingUpgrades.Group],
		amount: BuyAmount) -> void:
	_settlement = settlement
	_refresh_growth(text, amount)
	var count := 0
	var shown: Dictionary[ResourceDef, bool] = {}
	for group in groups:
		if not _rows.has(group.resource):
			_add_row(group.resource)
		var plan := settlement.upgrades.plan_group(group, amount)
		var is_kept := settlement.upgrades.is_kept(group.resource)
		_rows[group.resource].refresh(group, plan, is_kept, settlement.upgrades)
		shown[group.resource] = true
		if not is_kept:
			count += plan.level_count
	for resource in _rows:
		_rows[resource].visible = shown.has(resource)
	_all_button.text = "Improve all" if count == 0 else "Improve all: %d levels" % count
	_all_button.disabled = count == 0


func _refresh_growth(text: HexText, amount: BuyAmount) -> void:
	var growing := _settlement.upgrades.get_growing()
	for building in growing:
		if not _growth_buttons.has(building.definition):
			_add_growth_button(building.definition)
		var button := _growth_buttons[building.definition]
		button.text = "%s\n%s" % [building.definition.display_name,
				text.describe_upgrade(building.position, amount)]
		button.disabled = _settlement.upgrades.plan(building, amount).levels == 0
	for definition in _growth_buttons:
		_growth_buttons[definition].visible = growing.any(
				func(building: BuildingInstance) -> bool: return building.definition == definition)


func _add_growth_button(definition: BuildingDef) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(func() -> void:
		for building in _settlement.upgrades.get_growing():
			if building.definition == definition:
				growth_bought.emit(building))
	add_child(button)
	move_child(button, _growth_buttons.size())
	_growth_buttons[definition] = button


func _add_row(resource: ResourceDef) -> void:
	var row := LevelsRow.new()
	row.bought.connect(group_bought.emit.bind(resource))
	row.kept.connect(func(is_kept: bool) -> void:
		_settlement.upgrades.set_kept(resource, is_kept))
	add_child(row)
	_rows[resource] = row
