class_name Callings extends RefCounted
## What each settlement away from home is for. Settlers choose before they leave, see
## [Expeditions]. Changing it later takes knowledge.

signal changed

var _map: WorldMap
var _rules: WorldRules
var _discoveries: Discoveries
var _all: Array[CallingDef] = []
# By the region of the settlement.
var _taken: Dictionary[Vector2i, CallingDef] = {}
## Whether what one settlement is good at counts for every other.
var are_shared := false


func _init(map: WorldMap, rules: WorldRules, discoveries: Discoveries, all: Array) -> void:
	_map = map
	_rules = rules
	_discoveries = discoveries
	_all.assign(all)


## The calling of the settlement in a region, or null.
func get_calling(region: Vector2i) -> CallingDef:
	return _taken.get(region)


## Of all settlements that have one.
func get_all_taken() -> Array[CallingDef]:
	return _taken.values()


## What a settlement in this region could live from. Nobody chooses what they can't do
## yet, and home makes everything itself.
func get_choices(region: Vector2i) -> Array[CallingDef]:
	var land := _map.get_region(region)
	if land == null or region == World.HOME:
		return []
	return _all.filter(func(calling: CallingDef) -> bool:
		return calling.suits(land, _map) and (
				calling.workshop == null or _discoveries.allow(calling.workshop)))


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
	var share := 0.0
	for calling in _get_counting([region]):
		if calling.outposts.has(outpost):
			share = maxf(share, calling.outpost_share)
	return 1.0 + share


## How many times more fits on the wagons of a route between two settlements.
func get_wagon_factor(from: Vector2i, to: Vector2i) -> float:
	var share := 0.0
	for calling in _get_counting([from, to]):
		share = maxf(share, calling.wagon_share)
	return 1.0 + share


## Brings home what was learnt elsewhere, as much as fits.
func send_knowledge(world: World) -> void:
	var knowledge := world.catalog.rules.travellers.knowledge
	var home := world.get_settlement(World.HOME)
	for settlement in world.settlements:
		var calling := get_calling(settlement.region)
		if calling == null or not calling.sends_knowledge_home \
				or (home.storage.shared != null
				and home.storage.shared == settlement.storage.shared):
			continue
		var amount := minf(settlement.storage.get_amount(knowledge.id),
				home.storage.get_room(knowledge))
		if amount > 0.0:
			settlement.storage.add(knowledge.id, -amount)
			home.storage.store(knowledge, amount)


## Whether any settlement does that.
func is_sending_knowledge() -> bool:
	return _taken.values().any(func(calling: CallingDef) -> bool:
		return calling.sends_knowledge_home)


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


# Those that matter for some regions.
func _get_counting(regions: Array[Vector2i]) -> Array[CallingDef]:
	if are_shared:
		return get_all_taken()
	var counting: Array[CallingDef] = []
	for region in regions:
		if get_calling(region) != null:
			counting.append(get_calling(region))
	return counting


func _set_calling(calling: CallingDef, settlement: Settlement) -> void:
	_taken[settlement.region] = calling
	settlement.modifiers.set_calling(calling)
	changed.emit()
