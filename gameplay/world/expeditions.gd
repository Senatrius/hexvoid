class_name Expeditions extends RefCounted
## Workers and goods on their way to another region. Where nobody lives yet they
## found a settlement; otherwise they join the one that is there. The workers stay
## for good. One expedition at a time.
##
## The world is passed in and never kept, so the two don't keep each other alive.

signal left
signal arrived(settlement: Settlement, is_new: bool)

## Null while nobody is on the way.
var journey: Journey
var workers := 0
var goods: Dictionary[ResourceDef, float] = {}
## What they want to live from where they are going, or null.
var calling: CallingDef

var _map: WorldMap
var _rules: WorldRules
var _discoveries: Discoveries
var _scouting: Scouting
var _wagons: Wagons


func _init(map: WorldMap, rules: WorldRules, discoveries: Discoveries,
		scouting: Scouting, wagons: Wagons) -> void:
	_map = map
	_rules = rules
	_discoveries = discoveries
	_scouting = scouting
	_wagons = wagons


## Whether the player knows how to settle elsewhere.
func is_known() -> bool:
	return _rules.settling_discovery != null \
			and _discoveries.is_made(_rules.settling_discovery) and _scouting.is_gate_open()


func is_heading_for(hex: Vector2i) -> bool:
	return journey != null and journey.get_target() == hex


## The way from one region to another that people can live in, or none.
func get_way(from: Vector2i, region: WorldRegion) -> Array[Vector2i]:
	if region.hex == from or not region.is_scouted or region.kind.is_sea() \
			or _map.built_over.has(region.hex):
		return []
	return _map.get_way(from, region.hex, _scouting.has_boats())


## Settlements need room between them.
func is_far_enough(region: WorldRegion, world: World) -> bool:
	return world.settlements.all(func(settlement: Settlement) -> bool:
		return settlement.region == region.hex or HexMath.distance(
				settlement.region, region.hex) >= _rules.settlement_distance)


func can_add_wagon(plan: ExpeditionPlan, resource: ResourceDef, from: Settlement) -> bool:
	return plan.get_wagon_count() < _rules.most_wagons and from.storage.has(
			resource.id, _wagons.get_load(resource) * (plan.wagons.get(resource, 0) + 1))


func can_add_worker(plan: ExpeditionPlan, from: Settlement) -> bool:
	return plan.workers < mini(_rules.most_settlers, from.workforce.get_idle_count())


func get_seconds(steps: int) -> float:
	return steps * _rules.expedition_minutes * 60.0 / _scouting.get_speed()


## Settlers have to know what for, if there is anything to choose.
func has_purpose(plan: ExpeditionPlan, region: WorldRegion, world: World) -> bool:
	var choices := world.callings.get_choices(region.hex)
	return choices.has(plan.calling) or choices.is_empty()


## What travelling itself takes: wagons, food for the way and, for a new settlement,
## what it takes to found one. What is on the wagons comes on top.
func get_travel_cost(plan: ExpeditionPlan, steps: int,
		is_founding: bool) -> Dictionary[ResourceDef, float]:
	var cost := Amounts.times(_rules.wagon_cost, plan.get_wagon_count())
	Amounts.add_all(cost, Amounts.times(_rules.travel_food,
			(plan.workers + plan.get_wagon_count()) * steps))
	if is_founding:
		Amounts.add_all(cost, _rules.founding_cost)
	return cost


func can_send(plan: ExpeditionPlan, region: WorldRegion, world: World) -> bool:
	if not is_known() or journey != null:
		return false
	var from := world.current
	var steps := get_way(from.region, region).size() - 1
	var is_founding := world.get_settlement(region.hex) == null
	# Somebody has to stay there, and nobody travels for nothing.
	if steps <= 0 or (is_founding and (not is_far_enough(region, world)
					or not has_purpose(plan, region, world)
					or world.outposts.get_at(region.hex) != null)) \
			or plan.workers > mini(_rules.most_settlers, from.workforce.get_idle_count()) \
			or plan.get_wagon_count() > _rules.most_wagons \
			or (plan.workers == 0 and (is_founding or plan.wagons.is_empty())):
		return false
	return from.storage.can_pay(_get_whole_cost(plan, steps, is_founding))


func send(plan: ExpeditionPlan, region: WorldRegion, world: World) -> bool:
	if not can_send(plan, region, world):
		return false
	var from := world.current
	var way := get_way(from.region, region)
	var is_founding := world.get_settlement(region.hex) == null
	from.storage.pay(_get_whole_cost(plan, way.size() - 1, is_founding))
	from.workforce.leave(plan.workers)
	workers = plan.workers
	goods = _get_goods(plan)
	if is_founding:
		Amounts.add_all(goods, _rules.settler_supplies)
	calling = plan.calling if is_founding else null
	journey = Journey.new(way, get_seconds(way.size() - 1))
	left.emit()
	return true


## Also for time away.
func tick(world: World, delta: float) -> void:
	if journey == null or not journey.tick(delta):
		return
	var target := journey.get_target()
	var settlement := world.get_settlement(target)
	var is_new := settlement == null
	if is_new:
		settlement = world.settle(target, journey.get_start(), calling)
	settlement.workforce.join(workers)
	# Added as it is: wagons may bring more than a small camp usually holds.
	settlement.storage.add_all(goods)
	journey = null
	workers = 0
	goods = {}
	calling = null
	arrived.emit(settlement, is_new)


func to_save_data() -> Dictionary:
	if journey == null:
		return {}
	return {"journey": journey.to_save_data(), "workers": workers,
			"goods": Amounts.to_save_data(goods),
			"calling": "" if calling == null else String(calling.id)}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	if data.is_empty():
		return
	journey = Journey.from_save_data(data.journey, _map)
	if journey != null:
		workers = int(data.workers)
		goods = Amounts.from_save_data(data.goods, catalog)
		calling = catalog.callings.get(StringName(data.get("calling", "")))


func _get_goods(plan: ExpeditionPlan) -> Dictionary[ResourceDef, float]:
	var loaded: Dictionary[ResourceDef, float] = {}
	for resource in plan.wagons:
		loaded[resource] = _wagons.get_load(resource) * plan.wagons[resource]
	return loaded


func _get_whole_cost(plan: ExpeditionPlan, steps: int,
		is_founding: bool) -> Dictionary[ResourceDef, float]:
	var cost := get_travel_cost(plan, steps, is_founding)
	Amounts.add_all(cost, _get_goods(plan))
	return cost
