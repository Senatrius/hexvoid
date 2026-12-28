class_name LevelsSection extends VBoxContainer
## The levels of all buildings in one place, one row for each kind of goods that pays
## for them. One press improves a whole row, or every row that is ticked.

signal all_bought
## Only what is paid with [param resource].
signal group_bought(resource: ResourceDef)

var _settlement: Settlement
var _all_button := Button.new()
# By what pays, made once: a button that is made anew loses the click on it.
var _rows: Dictionary[ResourceDef, LevelsRow] = {}


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_all_button.focus_mode = Control.FOCUS_NONE
	_all_button.custom_minimum_size.y = 40.0
	_all_button.tooltip_text = "Improves every row that is ticked, by the amount chosen above"
	_all_button.pressed.connect(all_bought.emit)
	add_child(_all_button)


func refresh(settlement: Settlement, groups: Array[BuildingUpgrades.Group],
		amount: BuyAmount) -> void:
	_settlement = settlement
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


func _add_row(resource: ResourceDef) -> void:
	var row := LevelsRow.new()
	row.bought.connect(group_bought.emit.bind(resource))
	row.kept.connect(func(is_kept: bool) -> void:
		_settlement.upgrades.set_kept(resource, is_kept))
	add_child(row)
	_rows[resource] = row
