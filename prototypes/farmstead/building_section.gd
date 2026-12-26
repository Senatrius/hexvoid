class_name BuildingSection extends VBoxContainer
## Everything about the selected building in one place: what it makes, its
## workers, its better version, the research that improves it and a way to take
## it down. Also shows fields.

signal worker_added
signal worker_removed
signal improve_pressed
## The supply route switch of a gathering building, or a craft building's
## button that routes everything in reach to it.
signal route_pressed
signal upgrade_pressed
signal demolish_confirmed
signal recipe_picked(recipe: RecipeDef)
signal offer_accepted(visit: Visit)
signal traveller_sent_away(visit: Visit)
signal project_delivered(share: float)
signal project_given_up

var _description := Label.new()
var _project := ProjectSection.new()
var _market := MarketSection.new()
var _staff_row := HBoxContainer.new()
var _worker_label := Label.new()
var _remove_button := Button.new()
var _add_button := Button.new()
var _recipe_choice := OptionButton.new()
var _improve_button := Button.new()
var _route_button := Button.new()
var _upgrade_button := Button.new()
var _demolish_button := Button.new()
# The first press only asks, because there is no way back.
var _is_asking := false
var _shown_hex: Vector2i
var _recipes: Array[RecipeDef] = []
var _research_buttons: Dictionary[ResearchDef, ResearchButton] = {}


func setup(all_research: Array[ResearchDef], on_bought: Callable) -> void:
	_project.delivered.connect(project_delivered.emit)
	_project.given_up.connect(project_given_up.emit)
	add_child(_project)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_description)
	_market.accepted.connect(offer_accepted.emit)
	_market.sent_away.connect(traveller_sent_away.emit)
	add_child(_market)

	_worker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remove_button.text = "-"
	_remove_button.pressed.connect(worker_removed.emit)
	_add_button.text = "+"
	_add_button.pressed.connect(worker_added.emit)
	_staff_row.add_child(_worker_label)
	for button: Button in [_remove_button, _add_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = 40.0
		_staff_row.add_child(button)
	add_child(_staff_row)

	_recipe_choice.focus_mode = Control.FOCUS_NONE
	_recipe_choice.item_selected.connect(
			func(index: int) -> void: recipe_picked.emit(_recipes[index]))
	add_child(_recipe_choice)

	_route_button.pressed.connect(route_pressed.emit)
	_upgrade_button.pressed.connect(upgrade_pressed.emit)
	_improve_button.pressed.connect(improve_pressed.emit)
	for button: Button in [_route_button, _upgrade_button, _improve_button]:
		_add_wide_button(button)
	for research in all_research:
		var button := ResearchButton.new()
		button.setup(research, on_bought)
		add_child(button)
		_research_buttons[research] = button

	_demolish_button.add_theme_color_override("font_color", Color("ff9a8a"))
	_demolish_button.pressed.connect(_on_demolish_pressed)
	_demolish_button.mouse_exited.connect(_stop_asking)
	_add_wide_button(_demolish_button)


func refresh(world: World, text: HexText, hex: Vector2i, amount: BuyAmount) -> void:
	var site := world.projects.get_at(world.current.region, hex)
	for child: Control in get_children():
		child.visible = (child == _project) == (site != null)
	if site != null:
		_project.refresh(world, site)
		return
	var settlement := world.current
	var building := settlement.buildings.get_at(hex)
	if hex != _shown_hex:
		_shown_hex = hex
		_is_asking = false
	_description.text = text.describe_field(hex) if building == null \
			else text.describe_building(hex)
	_market.visible = building != null and building.definition.stalls > 0
	if _market.visible:
		_market.refresh(world)
	_refresh_workers(settlement, building)
	_refresh_recipes(settlement, building)
	_refresh_route(world, building)

	_upgrade_button.text = text.describe_upgrade(hex, amount)
	_upgrade_button.visible = not _upgrade_button.text.is_empty()
	_upgrade_button.disabled = building == null \
			or settlement.upgrades.plan(building, amount).levels == 0
	_improve_button.visible = settlement.construction.get_next_tier(hex) != null
	_improve_button.text = "Rebuild: " + text.describe_next_tier(hex)
	_improve_button.disabled = not settlement.construction.can_rebuild(hex)
	for research in _research_buttons:
		var button := _research_buttons[research]
		button.visible = building != null and research.is_for(building.definition) \
				and world.research.is_known(research, settlement.storage)
		if button.visible:
			button.refresh(world, amount)
	_demolish_button.text = ("Press again: " if _is_asking else "") \
			+ text.describe_demolition(hex)
	_demolish_button.disabled = \
			settlement.construction.get_problem(hex) != Construction.Problem.NONE


func _refresh_workers(settlement: Settlement, building: BuildingInstance) -> void:
	_staff_row.visible = building != null and building.definition.has_workers()
	if not _staff_row.visible:
		return
	_worker_label.text = "Workers: %d" % building.worker_count
	if settlement.gathering.get_gatherers().has(building):
		_worker_label.text += " (can use %d)" % \
				settlement.gathering.get_useful_worker_count(building)
	_remove_button.disabled = building.worker_count == 0
	_add_button.disabled = settlement.workforce.get_idle_count() == 0


func _refresh_recipes(settlement: Settlement, building: BuildingInstance) -> void:
	var recipes: Array[RecipeDef] = []
	if building != null and building.definition.production != null:
		recipes = settlement.production.get_recipes(building)
	_recipe_choice.visible = recipes.size() > 1
	# Filling the list again would close it while the player is choosing.
	if recipes != _recipes:
		_recipes = recipes
		_recipe_choice.clear()
		for recipe in recipes:
			_recipe_choice.add_item(recipe.display_name)
	if _recipe_choice.visible:
		_recipe_choice.select(recipes.find(settlement.production.get_recipe(building)))


func _refresh_route(world: World, building: BuildingInstance) -> void:
	var settlement := world.current
	var is_known := world.discoveries.is_made(world.catalog.rules.transport.routing)
	var is_user := building != null and building.definition.production != null
	_route_button.visible = is_known \
			and (is_user or settlement.ways.can_send_to_production(building))
	if not _route_button.visible:
		return
	_route_button.disabled = false
	if is_user:
		var possible := settlement.ways.get_possible_suppliers(building).size()
		_route_button.disabled = possible == 0
		_route_button.text = "Supplied by %d. Route %d more within %d hexes here" % [
				settlement.ways.get_suppliers(building).size(), possible,
				world.catalog.rules.transport.route_reach]
	elif not settlement.ways.sends_to_production(building.position):
		_route_button.text = "Sends to the camp. Press: to the nearest building that uses it"
	else:
		var user := settlement.buildings.get_at(settlement.ways.get_target(building.position))
		_route_button.text = "Sends to %s. Press: all to the camp" % (
				"production, but nothing uses it, so to the camp" if user == null
				else "the %s, the rest to the camp" % user.definition.display_name.to_lower())


func _add_wide_button(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 13)
	add_child(button)


func _on_demolish_pressed() -> void:
	if _is_asking:
		_is_asking = false
		demolish_confirmed.emit()
	else:
		_is_asking = true
		_demolish_button.text = "Press again: " + _demolish_button.text


func _stop_asking() -> void:
	_is_asking = false
	_demolish_button.text = _demolish_button.text.trim_prefix("Press again: ")
