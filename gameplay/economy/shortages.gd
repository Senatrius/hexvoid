class_name Shortages extends RefCounted
## Finds what a settlement lacks or will lack soon. Only reads: how stocks change is
## up to [StockTrends], and who should do something about it to [JobFinder].
##
## An empty stock alone is no shortage for a workshop: it just goes as fast as the
## goods come in. Only if it stands still most of the time, something is wrong.

enum Cause {
	NOBODY_WORKS, ## A building here makes it, but it is empty.
	TOO_LITTLE, ## Someone makes it or brings it, but not enough.
	NO_MAKER, ## Nothing here makes it.
}


## The share of what workshops could use that has to come in.
const ENOUGH_FOR_WORKSHOPS := 0.5
## Stocks go up and down a little all the time. One that falls by less than this share
## of what is used isn't running out.
const RIPPLE := 0.05


class Shortage:
	var resource: ResourceDef
	## Until none is left. 0.0 if that is now.
	var minutes := 0.0
	var cause := Cause.NO_MAKER
	## How much more per minute would end it.
	var missing := 0.0
	## A building that makes it, one without workers first. Or null.
	var maker: BuildingInstance


var _world: World
var _settlement: Settlement
var _rules: WorkerRules
# What arrives from outposts per minute. Finding their ways takes long, so only once
# for each look at everything.
var _from_outposts: Dictionary[ResourceDef, float] = {}


## Of the settlement the player looks at, unless another one is given.
func _init(world: World, rules: WorkerRules, settlement: Settlement = null) -> void:
	_world = world
	_settlement = world.current if settlement == null else settlement
	_rules = rules


## The most urgent first.
func get_all() -> Array[Shortage]:
	_look_at_outposts()
	var result: Array[Shortage] = []
	var needs := _settlement.upkeep.get_all_needs()
	var used_up := _get_used_in_production()
	var makers := _get_makers()
	for resource: ResourceDef in needs.merged(used_up):
		var wanted: float = used_up.get(resource, 0.0)
		var is_needed: bool = needs.get(resource, 0.0) > 0.0
		var shortage := Shortage.new()
		shortage.resource = resource
		shortage.maker = makers.get(resource)
		shortage.cause = _find_cause(resource, shortage.maker)
		var stand_ins: Array[ResourceDef] = []
		if is_needed and not used_up.has(resource):
			stand_ins = _settlement.upkeep.get_stand_ins(resource)
		if is_needed and _settlement.upkeep.get_missing().has(resource):
			shortage.missing = needs[resource] * (1.0 - _settlement.upkeep.get_supply(resource))
		elif _settlement.storage.get_amount(resource.id) < 1.0 and stand_ins.is_empty():
			var supplied := _get_supply(resource)
			if _is_brought_by_trade(resource) or supplied >= wanted * ENOUGH_FOR_WORKSHOPS:
				continue
			shortage.missing = wanted - supplied
		else:
			shortage.missing = -get_per_minute(resource, stand_ins)
			if shortage.missing <= (wanted + needs.get(resource, 0.0)) * RIPPLE \
					or _is_brought_by_trade(resource):
				continue
			shortage.minutes = _get_amount(resource, stand_ins) / shortage.missing
		if shortage.minutes < _rules.shortage_minutes:
			result.append(shortage)
	result.sort_custom(func(a: Shortage, b: Shortage) -> bool:
		return a.minutes < b.minutes)
	return result


## How fast a stock rises, with what comes from outposts in the long run, as of the
## last [method get_all].
## [param stand_ins] count for as much of it as they replace.
func get_per_minute(resource: ResourceDef, stand_ins: Array[ResourceDef] = []) -> float:
	var total: float = _settlement.trends.get_per_minute(resource) \
			+ _from_outposts.get(resource, 0.0)
	for other in stand_ins:
		total += get_per_minute(other) * other.replaces_amount
	return total


func _get_amount(resource: ResourceDef, stand_ins: Array[ResourceDef]) -> float:
	var total := _settlement.storage.get_amount(resource.id)
	for other in stand_ins:
		total += _settlement.storage.get_amount(other.id) * other.replaces_amount
	return total


func _find_cause(resource: ResourceDef, maker: BuildingInstance) -> Cause:
	if (maker != null and maker.worker_count > 0) or _from_outposts.has(resource) \
			or _is_brought_by_trade(resource) \
			or _settlement.steady_income.get_per_minute().has(resource):
		return Cause.TOO_LITTLE
	return Cause.NO_MAKER if maker == null else Cause.NOBODY_WORKS


# What workshops with someone in them would use per minute.
func _get_used_in_production() -> Dictionary[ResourceDef, float]:
	var used: Dictionary[ResourceDef, float] = {}
	for building in _settlement.production.get_producers():
		if building.worker_count > 0:
			Amounts.add_all(used, _settlement.production.get_input_per_minute(building))
	return used


# One building for each resource: one where someone works if there is any.
func _get_makers() -> Dictionary[ResourceDef, BuildingInstance]:
	var makers: Dictionary[ResourceDef, BuildingInstance] = {}
	for building in _settlement.buildings.get_workplaces():
		for resource in _settlement.goods.get_products(building):
			if not makers.has(resource) or makers[resource].worker_count == 0:
				makers[resource] = building
	return makers


# What comes in per minute, from people here, outposts and without anyone.
func _get_supply(resource: ResourceDef) -> float:
	var supply: float = _settlement.steady_income.get_per_minute().get(resource, 0.0) \
			+ _from_outposts.get(resource, 0.0)
	for building in _settlement.buildings.get_workplaces():
		if building.worker_count > 0 \
				and _settlement.goods.get_products(building).has(resource):
			supply += _settlement.carriers.get_delivered_per_minute(building,
					_settlement.goods.get_output_per_minute(building)).get(resource, 0.0)
	return supply


func _look_at_outposts() -> void:
	_from_outposts.clear()
	for outpost in _world.outposts.all:
		if outpost.is_built and outpost.home == _settlement.region:
			Amounts.add(_from_outposts, outpost.definition.gathers,
					_world.outposts.get_delivered_per_minute(outpost))


func _is_brought_by_trade(resource: ResourceDef) -> bool:
	return _world.trade.routes.any(func(route: TradeRoute) -> bool:
		return route.to == _settlement.region and route.resource == resource)
