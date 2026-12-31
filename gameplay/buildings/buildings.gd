class_name Buildings extends RefCounted
## Everything that stands in one settlement. Knows no prices and no rules about
## where something may stand; see [Prices] and [BuildingSites].

## Something was built, rebuilt or taken down.
signal changed
signal removed(hex: Vector2i)
## One of those that grow in place got larger.
signal grown

## The camp's hex.
var center: Vector2i

var _by_hex: Dictionary[Vector2i, BuildingInstance] = {}


func _init(camp_hex: Vector2i) -> void:
	center = camp_hex


## The building on a hex, or null.
func get_at(hex: Vector2i) -> BuildingInstance:
	return _by_hex.get(hex)


func get_all() -> Array[BuildingInstance]:
	return _by_hex.values()


func get_homes() -> Array[BuildingInstance]:
	return get_all().filter(func(building: BuildingInstance) -> bool:
		return building.definition.housing != null)


func get_workplaces() -> Array[BuildingInstance]:
	return get_all().filter(func(building: BuildingInstance) -> bool:
		return building.definition.has_workers())


## Buildings of a kind, those rebuilt into something better included.
func get_of_kind(definition: BuildingDef) -> Array[BuildingInstance]:
	return get_all().filter(func(building: BuildingInstance) -> bool:
		return definition.leads_to(building.definition))


func count(definition: BuildingDef) -> int:
	return get_of_kind(definition).size()


## The camp and the town around it, which grows outward from there.
func is_town(hex: Vector2i) -> bool:
	return hex == center or (_by_hex.has(hex) and _by_hex[hex].is_in_town)


## Set of all hexes that belong to the town.
func get_town() -> Dictionary[Vector2i, bool]:
	var town: Dictionary[Vector2i, bool] = {center: true}
	for hex in _by_hex:
		if _by_hex[hex].is_in_town:
			town[hex] = true
	return town


func touches_town(hex: Vector2i) -> bool:
	return HexMath.neighbors(hex).any(is_town)


func build(definition: BuildingDef, hex: Vector2i) -> BuildingInstance:
	var building := BuildingInstance.new(definition, hex)
	# What gathers from the land stays an outpost, wherever it stands, and a channel
	# doesn't make a town.
	building.is_in_town = definition.gathering == null and not definition.carries_water \
			and (hex == center or touches_town(hex))
	_by_hex[hex] = building
	changed.emit()
	return building


func rebuild(hex: Vector2i, definition: BuildingDef) -> void:
	_by_hex[hex].definition = definition
	changed.emit()


func add_levels(building: BuildingInstance, levels: int) -> void:
	building.level += levels
	if building.definition.grows_in_place:
		grown.emit()


func remove(hex: Vector2i) -> void:
	if _by_hex.erase(hex):
		removed.emit(hex)
		changed.emit()


func to_save_data() -> Dictionary:
	var data := {}
	for hex in _by_hex:
		var building := _by_hex[hex]
		data[hex] = {"id": String(building.definition.id), "workers": building.worker_count,
				"level": building.level, "progress": building.progress,
				"is_in_town": building.is_in_town}
	return data


## Leaves out buildings that no longer exist in the game. Their workers become
## idle.
func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for hex: Vector2i in data:
		var definition: BuildingDef = catalog.buildings.get(StringName(data[hex].id))
		if definition == null:
			continue
		var building := BuildingInstance.new(definition, hex)
		building.worker_count = int(data[hex].workers)
		building.level = int(data[hex].level)
		building.progress = data[hex].progress
		building.is_in_town = data[hex].is_in_town
		_by_hex[hex] = building
	changed.emit()
