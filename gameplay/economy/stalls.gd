class_name Stalls extends RefCounted
## Finds people who work for nothing because the stores are full of what they make: a
## workshop stands still then, and what others bring is lost. Only reads. What is
## missing is up to [Shortages].

## A stock counts as full from this share on, so one that is used a little and filled up
## again doesn't come and go.
const FULL := 0.99


class Stall:
	var resource: ResourceDef
	## How many could do something else without the stock ever falling.
	var idle_count := 0
	## Where they are, the building with the most workers first.
	var places: Array[BuildingInstance] = []


# Everyone who makes one kind of goods.
class Makers:
	var count := 0
	var per_minute := 0.0
	var places: Array[BuildingInstance] = []


var _world: World
var _settlement: Settlement


## Of the settlement the player looks at, unless another one is given.
func _init(world: World, settlement: Settlement = null) -> void:
	_world = world
	_settlement = world.current if settlement == null else settlement


## Where the most people work for nothing first.
func get_all() -> Array[Stall]:
	var makers := _get_makers()
	var used := {} if makers.is_empty() else _get_used()
	var stalls: Array[Stall] = []
	for resource in makers:
		var stall := Stall.new()
		stall.resource = resource
		stall.places = makers[resource].places
		stall.places.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
			return a.worker_count > b.worker_count)
		var needed: float = used.get(resource, 0.0) / maxf(makers[resource].per_minute, 0.001)
		stall.idle_count = floori(makers[resource].count * (1.0 - minf(needed, 1.0)))
		if stall.idle_count > 0:
			stalls.append(stall)
	stalls.sort_custom(func(a: Stall, b: Stall) -> bool: return a.idle_count > b.idle_count)
	return stalls


# By the main product, and only where there is no room for any other either.
func _get_makers() -> Dictionary[ResourceDef, Makers]:
	var result: Dictionary[ResourceDef, Makers] = {}
	for building in _settlement.buildings.get_workplaces():
		if building.worker_count == 0 or not _is_for_nothing(building):
			continue
		var resource := _settlement.goods.get_products(building)[0]
		var makers: Makers = result.get_or_add(resource, Makers.new())
		makers.count += building.worker_count
		makers.per_minute += _settlement.carriers.get_delivered_per_minute(building,
				_settlement.goods.get_output_per_minute(building)).get(resource, 0.0)
		makers.places.append(building)
	return result


func _is_for_nothing(building: BuildingInstance) -> bool:
	# What goes to a workshop doesn't need room at the camp.
	if _settlement.ways.sends_to_production(building.position) \
			and _settlement.ways.get_target(building.position) != RegionMap.NOWHERE:
		return false
	var products := _settlement.goods.get_products(building)
	return not products.is_empty() and products.all(_is_full)


func _is_full(resource: ResourceDef) -> bool:
	return _settlement.storage.get_room(resource) \
			<= _settlement.storage.get_capacity(resource) * (1.0 - FULL) \
			and not _is_sent_away(resource)


# What is used per minute all the time, so someone has to go on making it.
func _get_used() -> Dictionary[ResourceDef, float]:
	var used := _settlement.upkeep.get_all_needs().duplicate()
	for resource: ResourceDef in used.keys():
		for other in _settlement.upkeep.get_stand_ins(resource):
			Amounts.add(used, other, used[resource] / other.replaces_amount)
	for building in _settlement.production.get_producers():
		if building.worker_count > 0 and not _is_for_nothing(building):
			Amounts.add_all(used, _settlement.production.get_input_per_minute(building))
	return used


func _is_sent_away(resource: ResourceDef) -> bool:
	return _world.trade.routes.any(func(route: TradeRoute) -> bool:
		return route.from == _settlement.region and route.resource == resource)
