class_name Callings extends RefCounted
## What each settlement away from home makes its living from. The first choice is
## free, because settlers have to begin with something. Changing it takes knowledge.

signal changed

var _map: WorldMap
var _rules: WorldRules
var _discoveries: Discoveries
var _all: Array[CallingDef] = []
# By the region of the settlement.
var _taken: Dictionary[Vector2i, CallingDef] = {}


func _init(map: WorldMap, rules: WorldRules, discoveries: Discoveries, all: Array) -> void:
	_map = map
	_rules = rules
	_discoveries = discoveries
	_all.assign(all)


## The calling of the settlement in a region, or null.
func get_calling(region: Vector2i) -> CallingDef:
	return _taken.get(region)


## What a settlement in this region could live from. Nobody chooses what they can't do
## yet, and home makes everything itself.
func get_choices(region: Vector2i) -> Array[CallingDef]:
	var land := _map.get_region(region)
	if land == null or region == World.HOME:
		return []
	return _all.filter(func(calling: CallingDef) -> bool:
		return calling.suits(land, _map) and _discoveries.allow(calling.workshop))


func get_cost(region: Vector2i) -> Dictionary[ResourceDef, float]:
	var free: Dictionary[ResourceDef, float] = {}
	return _rules.calling_change_cost if _taken.has(region) else free


func can_take_up(calling: CallingDef, settlement: Settlement) -> bool:
	return get_calling(settlement.region) != calling \
			and get_choices(settlement.region).has(calling) \
			and settlement.storage.can_pay(get_cost(settlement.region))


func take_up(calling: CallingDef, settlement: Settlement) -> bool:
	if not can_take_up(calling, settlement):
		return false
	settlement.storage.pay(get_cost(settlement.region))
	_set_calling(calling, settlement)
	return true


## How many times more an outpost brings to the settlement in [param region].
func get_outpost_factor(region: Vector2i, outpost: OutpostDef) -> float:
	var calling := get_calling(region)
	return 1.0 + calling.outpost_share if calling != null and calling.outposts.has(outpost) else 1.0


func to_save_data() -> Dictionary:
	var data := {}
	for region in _taken:
		data[region] = String(_taken[region].id)
	return data


## After the settlements, because each has to know its own.
func load_save_data(data: Dictionary, settlements: Array[Settlement], catalog: Catalog) -> void:
	for settlement in settlements:
		var calling: CallingDef = catalog.callings.get(StringName(data.get(settlement.region, "")))
		if calling != null:
			_set_calling(calling, settlement)


func _set_calling(calling: CallingDef, settlement: Settlement) -> void:
	_taken[settlement.region] = calling
	settlement.modifiers.set_calling(calling)
	changed.emit()
