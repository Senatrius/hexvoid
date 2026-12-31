class_name JobFinder extends RefCounted
## Finds work for idle people: first where something runs short, then for whatever
## the stores are emptiest of. Never fills a job that would use something up, and sends
## nobody to make what there is enough of.
##
## People who work for nothing can be moved the same way. Everyone else who has work is
## left alone.

## How far ahead it looks when it compares stocks.
const MINUTES_AHEAD := 60.0
## Anything that runs short comes before everything that doesn't.
const URGENT := 1.0
const NO_USE := -1.0
## People who already work only move for goods with at least this share of the stores
## empty, or they would soon have to move again.
const WORTH_MOVING := 0.1


## What one more person in a building would change, per minute.
class Job:
	var made: Dictionary[ResourceDef, float] = {}
	var used: Dictionary[ResourceDef, float] = {}
	## How much good it would do, the higher the better.
	var use := NO_USE

	func shares_goods_with(other: Job) -> bool:
		return made.keys().any(other.touches) or used.keys().any(other.touches)

	func touches(resource: ResourceDef) -> bool:
		return made.has(resource) or used.has(resource)


## Someone who works for nothing, and where they would be of use.
class Move:
	var from: BuildingInstance
	var to: BuildingInstance

	func _init(old: BuildingInstance, new: BuildingInstance) -> void:
		from = old
		to = new


var _settlement: Settlement
var _shortages: Shortages
var _rules: WorkerRules
# What the plan so far comes to.
var _per_minute: Dictionary[ResourceDef, float] = {}
var _missing: Dictionary[ResourceDef, float] = {}
# How empty the stores have to be of something to make it.
var _least_empty := 0.0


func _init(settlement: Settlement, shortages: Shortages, rules: WorkerRules) -> void:
	_settlement = settlement
	_shortages = shortages
	_rules = rules


## A building for each idle person who is of use somewhere, one entry per person.
## Looks for shortages itself if they aren't given.
func plan(known: Array[Shortages.Shortage] = _shortages.get_all()) -> Array[BuildingInstance]:
	return _plan(known, _settlement.workforce.get_idle_count(), 0.0)


## Only people from [param stalls] for whom there is something better to do.
func plan_moves(stalls: Array[Stalls.Stall],
		known: Array[Shortages.Shortage] = _shortages.get_all()) -> Array[Move]:
	var leaving := _get_leaving(stalls)
	# Only for as long as the plan is made: nobody stands in two places.
	for building in leaving:
		building.worker_count -= 1
	var jobs := _plan(known, leaving.size(), WORTH_MOVING)
	for building in leaving:
		building.worker_count += 1
	var moves: Array[Move] = []
	for i in jobs.size():
		moves.append(Move.new(leaving[i], jobs[i]))
	return moves


## Returns how many people changed their work.
func move(stalls: Array[Stalls.Stall]) -> int:
	var moves := plan_moves(stalls)
	for each in moves:
		_settlement.workforce.unassign(each.from)
	for each in moves:
		_settlement.workforce.assign(each.to)
	return moves.size()


# One entry for each person who works for nothing. Goods take turns, so that no kind is
# left without anyone while others keep all their people.
func _get_leaving(stalls: Array[Stalls.Stall]) -> Array[BuildingInstance]:
	var by_stall: Array[Array] = []
	for stall in stalls:
		var people: Array[BuildingInstance] = []
		for building in stall.places:
			for i in building.worker_count:
				people.append(building)
		by_stall.append(people.slice(0, stall.idle_count))
	var leaving: Array[BuildingInstance] = []
	var is_done := false
	var turn := 0
	while not is_done:
		is_done = true
		for people in by_stall:
			if turn < people.size():
				leaving.append(people[turn])
				is_done = false
		turn += 1
	return leaving


func _plan(known: Array[Shortages.Shortage], idle: int,
		least_empty: float) -> Array[BuildingInstance]:
	var planned: Array[BuildingInstance] = []
	_least_empty = least_empty
	if idle <= 0:
		return planned
	_per_minute.clear()
	_missing.clear()
	for shortage in known:
		_missing[shortage.resource] = shortage.missing
	var jobs: Dictionary[BuildingInstance, Job] = {}
	for building in _settlement.buildings.get_workplaces():
		if _settlement.goods.get_products(building).any(_has_use):
			jobs[building] = _get_job(building)
	for i in idle:
		var best: BuildingInstance = null
		var best_use := 0.0
		for building in jobs:
			if jobs[building].use > best_use:
				best = building
				best_use = jobs[building].use
		if best == null:
			break
		var taken := jobs[best]
		_count(taken)
		planned.append(best)
		# Only for as long as the plan is made, to see what the next one would add.
		best.worker_count += 1
		jobs[best] = _get_job(best)
		# Everything else is worth as much as before, and there can be many jobs.
		for building in jobs:
			if building != best and jobs[building].shares_goods_with(taken):
				jobs[building].use = _get_use(jobs[building])
	for building in planned:
		building.worker_count -= 1
	return planned


## Returns how many people started to work.
func give_work() -> int:
	var planned := plan()
	for building in planned:
		_settlement.workforce.assign(building)
	return planned.size()


func _get_job(building: BuildingInstance) -> Job:
	var job := Job.new()
	var made := _get_made(building)
	var used := _get_used(building)
	building.worker_count += 1
	job.made = _get_increase(made, _get_made(building))
	job.used = _get_increase(used, _get_used(building))
	building.worker_count -= 1
	job.use = _get_use(job)
	return job


# No more than the carrier can take away.
func _get_made(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	return _settlement.carriers.get_delivered_per_minute(
			building, _settlement.goods.get_output_per_minute(building))


func _get_used(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	if building.definition.production == null:
		return {}
	return _settlement.production.get_input_per_minute(building)


static func _get_increase(before: Dictionary[ResourceDef, float],
		after: Dictionary[ResourceDef, float]) -> Dictionary[ResourceDef, float]:
	var increase: Dictionary[ResourceDef, float] = {}
	for resource in after:
		var more: float = after[resource] - before.get(resource, 0.0)
		if more > 0.001:
			increase[resource] = more
	return increase


func _count(job: Job) -> void:
	for resource in job.made:
		_per_minute[resource] = _get_per_minute(resource) + job.made[resource]
		if _missing.has(resource):
			_missing[resource] -= job.made[resource]
	for resource in job.used:
		_per_minute[resource] = _get_per_minute(resource) - job.used[resource]


# The higher the better, NO_USE if it would be a waste.
func _get_use(job: Job) -> float:
	for resource in job.used:
		var left := _get_per_minute(resource) - job.used[resource]
		if _is_missing(resource) or (left < 0.0 and
				_settlement.storage.get_amount(resource.id) < -left * _rules.lasting_minutes):
			return NO_USE
	var use := NO_USE
	for resource in job.made:
		var empty_share := _get_empty_share(resource)
		if _is_missing(resource):
			use = maxf(use, URGENT + empty_share)
		elif empty_share > _least_empty:
			use = maxf(use, empty_share)
	return use


# Working out a job takes far longer than this.
func _has_use(resource: ResourceDef) -> bool:
	return _is_missing(resource) or _get_empty_share(resource) > _least_empty


# Of the stores, in a while.
func _get_empty_share(resource: ResourceDef) -> float:
	var expected := _settlement.storage.get_amount(resource.id) \
			+ _get_per_minute(resource) * MINUTES_AHEAD
	return clampf(1.0 - expected / _settlement.storage.get_capacity(resource), 0.0, 1.0)


func _is_missing(resource: ResourceDef) -> bool:
	return _missing.get(resource, 0.0) > 0.0


func _get_per_minute(resource: ResourceDef) -> float:
	if not _per_minute.has(resource):
		_per_minute[resource] = _shortages.get_per_minute(resource)
	return _per_minute[resource]
