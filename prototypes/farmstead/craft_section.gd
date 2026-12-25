class_name CraftSection extends VBoxContainer
## Panel section for one kind of production building: build it, staff it and see
## what it made. Builds its controls from the definition, so new kinds need no new
## UI.

signal build_pressed
signal worker_added
signal worker_removed

var _definition: BuildingDef
var _build_button := Button.new()
var _staff_row := HBoxContainer.new()
var _product_label := Label.new()
var _remove_button := Button.new()
var _worker_label := Label.new()
var _add_button := Button.new()


func setup(definition: BuildingDef) -> void:
	_definition = definition
	add_theme_constant_override("separation", 4)
	for button: Button in [_build_button, _remove_button, _add_button]:
		button.focus_mode = Control.FOCUS_NONE
	_build_button.add_theme_font_size_override("font_size", 14)
	_build_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_button.pressed.connect(build_pressed.emit)
	add_child(_build_button)

	_product_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_product_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_remove_button.text = "-"
	_remove_button.custom_minimum_size.x = 32.0
	_remove_button.pressed.connect(worker_removed.emit)
	_worker_label.custom_minimum_size.x = 28.0
	_worker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_button.text = "+"
	_add_button.custom_minimum_size.x = 32.0
	_add_button.pressed.connect(worker_added.emit)
	for control: Control in [_product_label, _remove_button, _worker_label, _add_button]:
		_staff_row.add_child(control)
	add_child(_staff_row)


func refresh(settlement: Settlement, is_placing: bool) -> void:
	var count := settlement.buildings.count(_definition)
	visible = settlement.construction.is_known(_definition) or count > 0
	_build_button.text = "Cancel placement" if is_placing else "%s (%s)" % [
			_definition.display_name, CostText.cost(
					settlement.construction.prices.get_building_cost(_definition))]
	_build_button.disabled = not is_placing and not settlement.construction.can_afford(_definition)

	_staff_row.visible = count > 0
	var stocks := PackedStringArray()
	for recipe in _definition.production.recipes:
		for resource in recipe.output:
			if settlement.storage.known.has(resource.id) or stocks.is_empty():
				stocks.append("%s: %s/%s" % [resource.display_name,
						CostText.amount(settlement.storage.get_amount(resource.id)),
						CostText.amount(settlement.storage.get_capacity(resource))])
	_product_label.text = "\n".join(stocks)
	var workers := settlement.workforce.count_at(_definition)
	_worker_label.text = str(workers)
	_remove_button.disabled = workers == 0
	_add_button.disabled = settlement.workforce.get_idle_count() == 0
