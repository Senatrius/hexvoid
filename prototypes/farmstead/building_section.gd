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
signal target_pressed
signal upgrade_pressed
signal demolish_confirmed
signal work_list_changed(recipes: Array[RecipeDef])
signal kept_changed(resource: ResourceDef, share: float)
signal offer_accepted(visit: Visit)
signal traveller_sent_away(visit: Visit)
signal calling_picked(calling: CallingDef)
signal treasure_picked(treasure: TreasureDef)
signal project_delivered(share: float)
signal project_given_up

var _description := Label.new()
var _project := ProjectSection.new()
var _market := MarketSection.new()
var _calling := CallingSection.new()
var _treasure := TreasureSection.new()
var _staff_row := StepperRow.new()
var _work_list := WorkList.new()
var _keep_list := KeepList.new()
var _improve_button := Button.new()
var _route_button := Button.new()
var _target_button := Button.new()
var _upgrade_button := Button.new()
var _demolish_button := Button.new()
# The first press only asks, because there is no way back.
var _is_asking := false
var _shown_hex: Vector2i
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
	_calling.picked.connect(calling_picked.emit)
	add_child(_calling)

	_treasure.picked.connect(treasure_picked.emit)
	add_child(_treasure)

	_staff_row.added.connect(worker_added.emit)
	_staff_row.removed.connect(worker_removed.emit)
	add_child(_staff_row)

	_work_list.changed.connect(work_list_changed.emit)
	add_child(_work_list)
	_keep_list.changed.connect(kept_changed.emit)
	add_child(_keep_list)

	_route_button.pressed.connect(route_pressed.emit)
	_target_button.pressed.connect(target_pressed.emit)
	_upgrade_button.pressed.connect(upgrade_pressed.emit)
	_improve_button.pressed.connect(improve_pressed.emit)
	for button: Button in [_route_button, _target_button, _upgrade_button,
			_improve_button]:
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
		_market.visible = TravellerVisits.has_stalls(site)
		if _market.visible:
			_market.refresh(world)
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
	_calling.visible = building != null and hex == settlement.buildings.center \
			and not world.callings.get_choices(settlement.region).is_empty()
	if _calling.visible:
		_calling.refresh(world)
	_treasure.refresh(world, building)
	_refresh_workers(settlement, building)
	_work_list.refresh(settlement, building)
	_keep_list.refresh(settlement, building)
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
	var workers := "Workers: %d" % building.worker_count
	if settlement.gathering.get_gatherers().has(building):
		workers += " (can use %d)" % settlement.gathering.get_useful_worker_count(building)
	_staff_row.show_state(workers, building.worker_count > 0,
			settlement.workforce.get_idle_count() > 0)


func _refresh_route(world: World, building: BuildingInstance) -> void:
	var settlement := world.current
	var is_known := world.discoveries.is_made(world.catalog.rules.transport.routing)
	var is_user := building != null and building.definition.production != null
	_route_button.visible = is_known \
			and (is_user or settlement.ways.can_send_to_production(building))
	# With only one, the nearest is the only choice.
	_target_button.visible = _route_button.visible and not is_user \
			and settlement.ways.get_possible_targets(building.position).size() > 1
	_target_button.text = "Pick on the map where it sends to"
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
