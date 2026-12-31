class_name WorkList extends VBoxContainer
## The recipes of a workshop: which ones it makes, and in which order it tries them. Only
## shows if there is something to choose.

signal changed(recipes: Array[RecipeDef])

const UP_WIDTH := 44.0


# One line, whatever recipe it shows at the moment.
class Row extends HBoxContainer:
	var tick := TickBox.new()
	var up_button := Button.new()

	func _init() -> void:
		tick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		up_button.text = "Up"
		up_button.tooltip_text = "Comes before the one above it"
		up_button.focus_mode = Control.FOCUS_NONE
		up_button.custom_minimum_size.x = UP_WIDTH
		add_child(tick)
		add_child(up_button)


var _title := Label.new()
var _rows: Array[Row] = []
# What the rows show: the ones that are made in their order, then the others.
var _shown: Array[RecipeDef] = []
var _made: Array[RecipeDef] = []


func _init() -> void:
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.text = "Makes the first ticked one that has room and ingredients:"
	add_child(_title)


## [param building] may be null.
func refresh(settlement: Settlement, building: BuildingInstance) -> void:
	_shown.clear()
	visible = building != null and building.definition.production != null \
			and settlement.production.get_recipes(building).size() > 1
	if not visible:
		return
	_made = settlement.production.get_work_list(building).duplicate()
	_shown.assign(_made)
	for recipe in settlement.production.get_recipes(building):
		if not _shown.has(recipe):
			_shown.append(recipe)
	while _rows.size() < _shown.size():
		_add_row(_rows.size())
	for i in _rows.size():
		_rows[i].visible = i < _shown.size()
		if _rows[i].visible:
			_show_recipe(_rows[i], i, settlement, building)


static func describe_problem(settlement: Settlement, building: BuildingInstance,
		recipe: RecipeDef) -> String:
	var production := settlement.production
	if not production.has_room_for(building, recipe):
		return "stores full"
	var missing := production.get_lacking(building, recipe)
	if missing.is_empty():
		return ""
	var parts := PackedStringArray()
	for resource in missing:
		var is_kept := settlement.reserves.get_kept(resource) > 0.0 \
				and settlement.storage.get_amount(resource.id) \
				>= production.get_input(building, recipe)[resource]
		parts.append("%s %s" % ["leaves you the" if is_kept else "lacks",
				resource.display_name.to_lower()])
	return ", ".join(parts)


func _show_recipe(row: Row, index: int, settlement: Settlement,
		building: BuildingInstance) -> void:
	var recipe := _shown[index]
	var is_made := index < _made.size()
	var state := describe_problem(settlement, building, recipe)
	if state.is_empty() and is_made and recipe == settlement.production.get_recipe(building):
		state = "now" if building.worker_count > 0 else "next"
	row.tick.text = recipe.display_name + ("" if state.is_empty() else " (%s)" % state)
	row.tick.set_pressed_no_signal(is_made)
	# A workshop always makes something.
	row.tick.disabled = is_made and _made.size() == 1
	row.up_button.visible = is_made and _made.size() > 1
	row.up_button.disabled = index == 0


func _add_row(index: int) -> void:
	var row := Row.new()
	row.tick.pressed.connect(_toggle.bind(index))
	row.up_button.pressed.connect(_move_up.bind(index))
	add_child(row)
	_rows.append(row)


func _toggle(index: int) -> void:
	var recipes := _made.duplicate()
	if index < recipes.size():
		recipes.remove_at(index)
	else:
		recipes.append(_shown[index])
	changed.emit(recipes)


func _move_up(index: int) -> void:
	var recipes := _made.duplicate()
	var recipe: RecipeDef = recipes.pop_at(index)
	recipes.insert(index - 1, recipe)
	changed.emit(recipes)
