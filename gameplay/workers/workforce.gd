class_name Workforce extends RefCounted
## The workers of a settlement: how many there are, where they live and which
## building they are assigned to.

## Someone started or stopped working somewhere.
signal assigned

## All workers, whether they are assigned somewhere or not.
var count := 0

var _buildings: Buildings
var _storage: CampStorage
var _modifiers: Modifiers
var _rules: WorkerRules


func _init(buildings: Buildings, storage: CampStorage, modifiers: Modifiers,
		rules: WorkerRules) -> void:
	_buildings = buildings
	_storage = storage
	_modifiers = modifiers
	_rules = rules


func get_idle_count() -> int:
	var idle := count
	for building in _buildings.get_all():
		idle -= building.worker_count
	return idle


# --- Room and price ---

## Room in a home of this kind.
func get_room(definition: BuildingDef, hex := RegionMap.NOWHERE) -> int:
	if definition.pop_capacity == 0:
		return 0
	return definition.pop_capacity \
			+ roundi(_modifiers.get_sum(ModifierDef.Stat.HOUSING, definition, hex))


func get_housing() -> int:
	var housing := 0
	for building in _buildings.get_all():
		housing += get_room(building.definition, building.position)
	return housing


func has_room() -> bool:
	return count < get_housing()


func get_cost() -> Dictionary[ResourceDef, float]:
	var factor := pow(_rules.cost_growth, count) \
			/ (1.0 + _modifiers.get_sum(ModifierDef.Stat.WORKER_PRICE))
	return Amounts.rounded_up(Amounts.times(_rules.cost, factor))


## Someone needs work to do first, so hiring starts with the first workplace.
func is_hiring() -> bool:
	return not _buildings.get_workplaces().is_empty()


func can_hire() -> bool:
	return is_hiring() and has_room() and _storage.can_pay(get_cost())


## New workers are idle until they are assigned to a building.
func hire() -> bool:
	if not can_hire():
		return false
	_storage.pay(get_cost())
	count += 1
	return true


## People who join without the usual price, such as a wanderer or settlers. They come
## even if there is no room yet.
func join(newcomers := 1) -> void:
	count += newcomers


## Idle workers who go to live elsewhere.
func leave(leavers: int) -> void:
	count -= mini(leavers, get_idle_count())


# --- Assigning ---

func assign(building: BuildingInstance) -> bool:
	if building == null or not building.definition.has_workers() or get_idle_count() <= 0:
		return false
	building.add_worker()
	assigned.emit()
	return true


func unassign(building: BuildingInstance) -> bool:
	if building == null or building.worker_count == 0:
		return false
	building.remove_worker()
	assigned.emit()
	return true


func count_at(definition: BuildingDef) -> int:
	var total := 0
	for building in _buildings.get_of_kind(definition):
		total += building.worker_count
	return total


## Sends an idle worker to the building of a kind that has the fewest.
func assign_to_kind(definition: BuildingDef) -> bool:
	return assign_to_any(_buildings.get_of_kind(definition))


func unassign_from_kind(definition: BuildingDef) -> bool:
	return unassign_from_any(_buildings.get_of_kind(definition))


## The same for any buildings.
func assign_to_any(buildings: Array) -> bool:
	return not buildings.is_empty() and assign(_sort_by_workers(buildings).front())


func unassign_from_any(buildings: Array) -> bool:
	return not buildings.is_empty() and unassign(_sort_by_workers(buildings).back())


func to_save_data() -> Dictionary:
	return {"count": count}


func load_save_data(data: Dictionary) -> void:
	count = int(data.count)


static func _sort_by_workers(buildings: Array) -> Array:
	var sorted := buildings.duplicate()
	sorted.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
		return a.worker_count < b.worker_count)
	return sorted
