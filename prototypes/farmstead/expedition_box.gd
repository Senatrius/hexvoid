class_name ExpeditionBox extends VBoxContainer
## Packs an expedition: how many workers go, and what goes on the wagons. What is
## packed stays while the player looks at other regions, until it is sent.

signal sent(plan: ExpeditionPlan, region: WorldRegion)

var _plan := ExpeditionPlan.new()
var _region: WorldRegion
var _calling_choice := OptionButton.new()
var _calling_label := Label.new()
# What the entries of the choice stand for. The first one is no calling yet.
var _callings: Array[CallingDef] = []
var _workers_row := StepperRow.new()
var _wagons_label := Label.new()
# One for every resource, made once: a row that is made anew loses the click on it.
var _rows: Dictionary[ResourceDef, StepperRow] = {}
var _list := VBoxContainer.new()
var _cost_label := Label.new()
var _send_button := Button.new()


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_calling_choice.focus_mode = Control.FOCUS_NONE
	_calling_choice.item_selected.connect(
			func(index: int) -> void: _plan.calling = _callings[index])
	add_child(_calling_choice)
	add_child(_calling_label)
	_workers_row.added.connect(func() -> void: _plan.workers += 1)
	_workers_row.removed.connect(func() -> void: _plan.workers -= 1)
	add_child(_workers_row)
	add_child(_wagons_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 50.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	add_child(scroll)
	_send_button.focus_mode = Control.FOCUS_NONE
	_send_button.custom_minimum_size.y = 36.0
	_send_button.pressed.connect(func() -> void: sent.emit(_plan, _region))
	add_child(_send_button)
	for label: Label in [_calling_label, _wagons_label, _cost_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 14)
	add_child(_cost_label)


## Starts packing from nothing.
func clear() -> void:
	_plan = ExpeditionPlan.new()


func refresh(world: World, region: WorldRegion) -> void:
	_region = region
	var expeditions := world.expeditions
	var from := world.current
	var rules := world.catalog.rules.world
	# Some may have found work since they were chosen.
	_plan.workers = mini(_plan.workers, from.workforce.get_idle_count())
	_workers_row.show_state("Workers: %d of %d idle" % [_plan.workers,
			from.workforce.get_idle_count()], _plan.workers > 0,
			expeditions.can_add_worker(_plan, from))
	_wagons_label.text = "Wagons: %d of %d" % [_plan.get_wagon_count(), rules.most_wagons]
	for resource in world.catalog.get_wares():
		_refresh_row(world, resource)

	var steps := expeditions.get_way(from.region, region).size() - 1
	var is_founding := world.get_settlement(region.hex) == null
	_refresh_callings(world, is_founding)
	_send_button.text = "Found a settlement" if is_founding else "Send them there"
	_send_button.disabled = not expeditions.can_send(_plan, region, world)
	_cost_label.text = _describe_trip(world, steps, is_founding)


## Whether the player has to say what a new settlement is for.
func is_choosing_purpose() -> bool:
	return _calling_choice.visible


func _refresh_callings(world: World, is_founding: bool) -> void:
	var choices: Array[CallingDef] = []
	if is_founding:
		choices = world.callings.get_choices(_region.hex)
	_calling_choice.visible = not choices.is_empty()
	_calling_label.visible = _calling_choice.visible
	# Another region may not suit what was chosen for the last one.
	if not choices.has(_plan.calling):
		_plan.calling = null
	choices.push_front(null)
	# Filling the list again would close it while the player is choosing.
	if choices != _callings:
		_callings = choices
		_calling_choice.clear()
		for calling in choices:
			_calling_choice.add_item("What will it be for?" if calling == null
					else calling.display_name)
	_calling_choice.select(_callings.find(_plan.calling))
	_calling_label.text = "It can hardly be changed later." if _plan.calling == null \
			else _plan.calling.description


func _describe_trip(world: World, steps: int, is_founding: bool) -> String:
	if is_founding and not world.expeditions.is_far_enough(_region, world):
		return "Too close to another settlement. They have to be %d regions apart." \
				% world.catalog.rules.world.settlement_distance
	if is_founding and not world.expeditions.has_purpose(_plan, _region, world):
		return "Choose what the settlement will be for."
	if is_founding and _plan.workers == 0:
		return "At least one idle worker has to go. Workers stay there for good."
	var cost := world.expeditions.get_travel_cost(_plan, steps, is_founding)
	if Amounts.total(cost) <= 0.0:
		return "Choose what to send. Workers stay there for good."
	var text := "%s, for %s." % [RegionText.duration(world.expeditions.get_seconds(steps)),
			CostText.cost(cost)]
	return text + (" They also bring %s." % CostText.cost(
			world.catalog.rules.world.settler_supplies) if is_founding else "")


func _refresh_row(world: World, resource: ResourceDef) -> void:
	if not _rows.has(resource):
		_rows[resource] = StepperRow.new()
		_rows[resource].added.connect(func() -> void: _plan.change_wagons(resource, 1))
		_rows[resource].removed.connect(func() -> void: _plan.change_wagons(resource, -1))
		_list.add_child(_rows[resource])
	var count: int = _plan.wagons.get(resource, 0)
	var on_one := world.wagons.get_load(resource)
	var row := _rows[resource]
	row.visible = count > 0 or world.current.storage.has(resource.id, on_one)
	row.show_state("%s (%s)" % [resource.display_name, CostText.amount(on_one)], count > 0,
			world.expeditions.can_add_wagon(_plan, resource, world.current), str(count))
