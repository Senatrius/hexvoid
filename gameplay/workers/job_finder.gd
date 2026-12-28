class_name JobFinder extends RefCounted
## Finds work for idle people: first where something runs short, then for whatever
## the stores are emptiest of. Leaves everyone alone who already has work, never
## fills a job that would use something up, and sends nobody to make what there is
## enough of.

## How far ahead it looks when it compares stocks.
const MINUTES_AHEAD := 60.0
## Anything that runs short comes before everything that doesn't.
const URGENT := 1.0
const NO_USE := -1.0


## What one more person in a building would change, per minute.
class Job:
	var made: Dictionary[ResourceDef, float] = {}
	var used: Dictionary[ResourceDef, float] = {}


var _settlement: Settlement
var _shortages: Shortages
var _rules: WorkerRules
# What the plan so far comes to.
var _per_minute: Dictionary[ResourceDef, float] = {}
var _missing: Dictionary[ResourceDef, float] = {}


func _init(settlement: Settlement, shortages: Shortages, rules: WorkerRules) -> void:
	_settlement = settlement
	_shortages = shortages
	_rules = rules


## A building for each idle person who is of use somewhere, one entry per person.
## Looks for shortages itself if they aren't given.
func plan(known: Array[Shortages.Shortage] = _shortages.get_all()) -> Array[BuildingInstance]:
	var planned: Array[BuildingInstance] = []
	var idle := _settlement.workforce.get_idle_count()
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
			var use := _get_use(jobs[building])
			if use > best_use:
				best = building
				best_use = use
		if best == null:
			break
		_count(jobs[best])
		planned.append(best)
		# Only for as long as the plan is made, to see what the next one would add.
		best.worker_count += 1
		jobs[best] = _get_job(best)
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
		elif empty_share > 0.0:
			use = maxf(use, empty_share)
	return use


# Working out a job takes far longer than this.
func _has_use(resource: ResourceDef) -> bool:
	return _is_missing(resource) or _get_empty_share(resource) > 0.0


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
