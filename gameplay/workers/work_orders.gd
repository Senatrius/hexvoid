class_name WorkOrders extends RefCounted
## Which workplaces of a settlement find their people by themselves, as the player
## decided. Workplaces come in groups with one switch each: a kind of building with its
## better versions, and mines by what is dug there. Who then goes where is up to
## [WorkManager].

## People who are left without work, for journeys.
var free_count := 0

var _buildings: Buildings
var _goods: BuildingGoods
# The simplest version of every kind people can work in.
var _kinds: Array[BuildingDef] = []
var _is_everything_managed := false
# Names of groups that are the other way round.
var _exceptions: Dictionary[StringName, bool] = {}


func _init(buildings: Buildings, goods: BuildingGoods, definitions: Array[BuildingDef]) -> void:
	_buildings = buildings
	_goods = goods
	for definition in definitions:
		if definition.has_workers() and not definitions.any(
				func(other: BuildingDef) -> bool:
					return other != definition and other.leads_to(definition)):
			_kinds.append(definition)


## All workplaces there are, by the name of their group and kinds in a fixed order.
func get_groups() -> Dictionary[StringName, Array]:
	var by_kind: Dictionary[BuildingDef, Array] = {}
	for building in _buildings.get_workplaces():
		by_kind.get_or_add(_get_kind(building.definition), []).append(building)
	var groups: Dictionary[StringName, Array] = {}
	for kind in _kinds:
		for building: BuildingInstance in by_kind.get(kind, []):
			groups.get_or_add(get_group_of(building), []).append(building)
	return groups


## The name of the group a workplace belongs to. Stays the same for good.
func get_group_of(building: BuildingInstance) -> StringName:
	var kind := _get_kind(building.definition)
	if not kind.is_mine():
		return kind.id
	return StringName("%s %s" % [kind.id, _goods.get_main_product(building).id])


func is_managed(building: BuildingInstance) -> bool:
	return is_group_managed(get_group_of(building))


func is_group_managed(group: StringName) -> bool:
	return _is_everything_managed != _exceptions.has(group)


func is_any_managed() -> bool:
	return _is_everything_managed or not _exceptions.is_empty()


## Also counts for groups that come later.
func is_everything_managed() -> bool:
	return _is_everything_managed and _exceptions.is_empty()


func set_group_managed(group: StringName, is_on: bool) -> void:
	if is_on == _is_everything_managed:
		_exceptions.erase(group)
	else:
		_exceptions[group] = true


func set_everything_managed(is_on: bool) -> void:
	_is_everything_managed = is_on
	_exceptions.clear()


func to_save_data() -> Dictionary:
	return {"everything": _is_everything_managed, "free": free_count,
			"exceptions": _exceptions.keys().map(
					func(group: StringName) -> String: return String(group))}


func load_save_data(data: Dictionary) -> void:
	_is_everything_managed = data.get("everything", false)
	free_count = int(data.get("free", 0))
	for group: String in data.get("exceptions", []):
		_exceptions[StringName(group)] = true


# The simplest version of it.
func _get_kind(definition: BuildingDef) -> BuildingDef:
	for kind in _kinds:
		if kind.leads_to(definition):
			return kind
	return definition
