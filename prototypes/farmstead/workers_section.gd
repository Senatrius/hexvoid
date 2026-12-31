class_name WorkersSection extends VBoxContainer
## Everyone's work in one place: a row for each group of [WorkOrders], with a switch that
## lets people find their way there and back by themselves.

signal worker_added(group: StringName)
signal worker_removed(group: StringName)
signal managed(group: StringName, is_on: bool)
signal everything_managed(is_on: bool)
signal free_changed(difference: int)


class Row extends HBoxContainer:
	var tick := TickBox.new()
	var staff := StepperRow.new()

	func _init() -> void:
		tick.tooltip_text = "Ticked: people come and go by themselves"
		staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(tick)
		add_child(staff)


var _title := Label.new()
var _all_tick := TickBox.new()
var _free_row := StepperRow.new()
var _rows: Dictionary[StringName, Row] = {}


func _init() -> void:
	add_theme_constant_override("separation", 4)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_title)
	_all_tick.text = "Everyone finds work by themselves"
	_all_tick.tooltip_text = "Also in buildings that come later. People leave what the " \
			+ "stores are full of, for what is needed, and stay there for a while"
	_all_tick.pressed.connect(func() -> void: everything_managed.emit(_all_tick.button_pressed))
	add_child(_all_tick)
	_free_row.added.connect(free_changed.emit.bind(1))
	_free_row.removed.connect(free_changed.emit.bind(-1))
	add_child(_free_row)


func refresh(world: World) -> void:
	var settlement := world.current
	var orders := settlement.work_orders
	var idle := settlement.workforce.get_idle_count()
	_title.text = "%d people, %s" % [settlement.workforce.count,
			"all at work" if idle <= 0 else "%d without work" % idle]
	var can_manage := world.work_manager.is_known(world)
	_all_tick.visible = can_manage
	_all_tick.set_pressed_no_signal(orders.is_everything_managed())
	_free_row.visible = can_manage and orders.is_any_managed() \
			and (world.explorers.is_known() or world.expeditions.is_known())
	_free_row.show_state("Keep free for journeys", orders.free_count > 0,
			orders.free_count < settlement.workforce.count, str(orders.free_count))
	var groups := orders.get_groups()
	var idlers := _count_idlers(Stalls.new(world).get_all(), orders)
	for group in _rows:
		_rows[group].visible = groups.has(group)
	for group in groups:
		if not _rows.has(group):
			_add_row(group)
		_rows[group].tick.visible = can_manage
		_show_group(_rows[group], groups[group], settlement,
				can_manage and orders.is_group_managed(group), idle > 0, idlers.get(group, 0))


func _show_group(row: Row, buildings: Array, settlement: Settlement, is_managed: bool,
		has_idle: bool, idler_count: int) -> void:
	var workers := 0
	for building: BuildingInstance in buildings:
		workers += building.worker_count
	var text := _name_buildings(buildings, settlement.goods)
	if idler_count > 0:
		text += "\n%d for nothing" % idler_count
	row.tick.set_pressed_no_signal(is_managed)
	# They would be sent back soon.
	row.staff.show_state(text, workers > 0 and not is_managed, has_idle and not is_managed,
			str(workers))


static func _name_buildings(buildings: Array, goods: BuildingGoods) -> String:
	var names := PackedStringArray()
	for building: BuildingInstance in buildings:
		var building_name := building.definition.display_name
		if building.definition.is_mine():
			# Which kind of mine matters less than what comes out of it.
			building_name = "%s mine" % goods.get_main_product(building).display_name
		if not names.has(building_name):
			names.append(building_name)
	return ", ".join(names) + ("" if buildings.size() == 1 else " (%d)" % buildings.size())


# People who work for nothing, by group.
static func _count_idlers(stalls: Array[Stalls.Stall],
		orders: WorkOrders) -> Dictionary[StringName, int]:
	var counts: Dictionary[StringName, int] = {}
	for stall in stalls:
		var left := stall.idle_count
		for building in stall.places:
			var group := orders.get_group_of(building)
			var here := mini(left, building.worker_count)
			counts[group] = counts.get(group, 0) + here
			left -= here
	return counts


func _add_row(group: StringName) -> void:
	var row := Row.new()
	row.tick.pressed.connect(func() -> void: managed.emit(group, row.tick.button_pressed))
	row.staff.added.connect(worker_added.emit.bind(group))
	row.staff.removed.connect(worker_removed.emit.bind(group))
	add_child(row)
	_rows[group] = row
