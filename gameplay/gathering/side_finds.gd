class_name SideFinds extends RefCounted
## What turns up while workers dig for something else, thanks to a wonder: precious ore
## in mines, any ore in quarries. Only kinds the settlement has had before, a random
## one each time.

var _storage: CampStorage
var _modifiers: Modifiers
var _precious: Array[ResourceDef] = []
var _ores: Array[ResourceDef] = []
# How much of the next piece is there.
var _progress: Dictionary[Vector2i, float] = {}


func _init(buildings: Buildings, storage: CampStorage, modifiers: Modifiers,
		all_deposits: Array[ResourceDef]) -> void:
	_storage = storage
	_modifiers = modifiers
	_ores = all_deposits.filter(func(resource: ResourceDef) -> bool: return resource.is_ore())
	_precious = _ores.filter(func(resource: ResourceDef) -> bool: return resource.is_precious())
	buildings.removed.connect(func(hex: Vector2i) -> void: _progress.erase(hex))


## What turns up on average along with [param amount] of what workers are after.
func get_average(building: BuildingInstance, amount: float) -> Dictionary[ResourceDef, float]:
	var average: Dictionary[ResourceDef, float] = {}
	for find: Array in _get_finds(building):
		for resource: ResourceDef in find[1]:
			Amounts.add(average, resource, amount * find[0] / find[1].size())
	return average


## Whole pieces that turned up while [param amount] was dug.
func dig(building: BuildingInstance, amount: float) -> Dictionary[ResourceDef, float]:
	var found: Dictionary[ResourceDef, float] = {}
	for find: Array in _get_finds(building):
		var progress: float = _progress.get(building.position, 0.0) + amount * find[0]
		while progress >= Mining.DONE:
			progress = maxf(progress - 1.0, 0.0)
			Amounts.add(found, find[1].pick_random(), 1.0)
		_progress[building.position] = progress
	return found


func to_save_data() -> Dictionary:
	return {"progress": Dictionary(_progress)}


func load_save_data(data: Dictionary) -> void:
	_progress.assign(data.get("progress", {}))


# Pairs of a share and the kinds it is shared by.
func _get_finds(building: BuildingInstance) -> Array[Array]:
	var finds: Array[Array] = []
	for kind: Array in [[ModifierDef.Stat.PRECIOUS_FINDS, _precious],
			[ModifierDef.Stat.ORE_FINDS, _ores]]:
		var share := _modifiers.get_sum(kind[0], building.definition, building.position)
		if share <= 0.0:
			continue
		var known: Array = kind[1].filter(func(resource: ResourceDef) -> bool:
			return _storage.known.has(resource.id))
		if not known.is_empty():
			finds.append([share, known])
	return finds
