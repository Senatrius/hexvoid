class_name JobFinder extends RefCounted
## Finds work for idle people: first where something runs short, then for whatever
## the stores are emptiest of. Never fills a job that would use something up, and sends
## nobody to make what there is enough of.
##
## People who work for nothing can be moved the same way. Everyone else who has work is
## left alone, unless they are asked to [method help].
##
## With [WorkOrders] it only looks at workplaces that find their people by themselves.

## How far ahead it looks when it compares stocks.
const MINUTES_AHEAD := 60.0
## Anything that runs short comes before everything that doesn't.
const URGENT := 1.0
const NO_USE := -1.0
## People who already work only move for goods with at least this share of the stores
## empty, or they would soon have to move again.
const WORTH_MOVING := 0.1
## No store is that empty.
const ONLY_SHORTAGES := 1.0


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
var _orders: WorkOrders
# What the plan so far comes to.
var _per_minute: Dictionary[ResourceDef, float] = {}
var _missing: Dictionary[ResourceDef, float] = {}
# How empty the stores have to be of something to make it.
var _least_empty := 0.0


func _init(settlement: Settlement, shortages: Shortages, rules: WorkerRules,
		orders: WorkOrders = null) -> void:
	_settlement = settlement
	_shortages = shortages
	_rules = rules
	_orders = orders


## A building for each idle person who is of use somewhere, one entry per person.
## Looks for shortages itself if they aren't given.
func plan(known: Array[Shortages.Shortage] = _shortages.get_all()) -> Array[BuildingInstance]:
	return _plan(known, _settlement.workforce.get_idle_count(), 0.0)


## Only people from [param stalls] for whom there is something better to do.
func plan_moves(stalls: Array[Stalls.Stall],
		known: Array[Shortages.Shortage] = _shortages.get_all()) -> Array[Move]:
	return _plan_moves(_get_leaving(stalls), known,
			WORTH_MOVING if _orders == null else _rules.worth_going)


# Fewer moves than people in [param leaving] if there isn't enough to do for all.
func _plan_moves(leaving: Array[BuildingInstance], known: Array[Shortages.Shortage],
		least_empty: float) -> Array[Move]:
	# Only for as long as the plan is made: nobody stands in two places.
	for building in leaving:
		building.worker_count -= 1
	var jobs := _plan(known, leaving.size(), least_empty)
	for building in leaving:
		building.worker_count += 1
	var moves: Array[Move] = []
	for i in jobs.size():
		moves.append(Move.new(leaving[i], jobs[i]))
	return moves


## Returns how many people changed their work.
func move(stalls: Array[Stalls.Stall],
		known: Array[Shortages.Shortage] = _shortages.get_all()) -> int:
	return _carry_out(plan_moves(stalls, known))


## Work for up to [param idle] of the people without any. Returns how many got some.
func employ(known: Array[Shortages.Shortage], idle: int) -> int:
	var planned := _plan(known, idle, _rules.worth_going)
	for building in planned:
		_settlement.workforce.assign(building)
	return planned.size()


## Sends people to what runs short, away from goods there are enough of for a long time
## even without them. Returns how many went.
func help(known: Array[Shortages.Shortage]) -> int:
	if known.is_empty():
		return 0
	_start_plan(known)
	return _carry_out(_plan_moves(_get_spare(), known, ONLY_SHORTAGES))


## Lets up to [param wanted] people go, those who work for nothing first. Returns how
## many went.
func release(stalls: Array[Stalls.Stall], wanted: int) -> int:
	_start_plan(_shortages.get_all())
	var leaving := _get_leaving(stalls)
	if leaving.size() < wanted:
		leaving = _get_spare()
	leaving = leaving.slice(0, wanted)
	for building in leaving:
		_settlement.workforce.unassign(building)
	return leaving.size()


func _carry_out(moves: Array[Move]) -> int:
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
		for building in stall.places.filter(_is_open):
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


# One entry for each person whose goods last long without them, from the fullest stores
# first.
func _get_spare() -> Array[BuildingInstance]:
	var buildings := _settlement.buildings.get_workplaces().filter(
			func(building: BuildingInstance) -> bool:
				return building.worker_count > 0 and _is_open(building))
	var fill: Dictionary[BuildingInstance, float] = {}
	for building: BuildingInstance in buildings:
		var resource := _settlement.goods.get_products(building)[0]
		fill[building] = _settlement.storage.get_amount(resource.id) \
				/ _settlement.storage.get_capacity(resource)
	buildings.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
		return fill[a] > fill[b])
	var spare: Array[BuildingInstance] = []
	for building: BuildingInstance in buildings:
		var before := building.worker_count
		while building.worker_count > 0:
			building.worker_count -= 1
			# What the last one adds.
			var made := _get_job(building).made
			if not made.keys().all(_lasts_without.bind(made)):
				break
			for resource in made:
				_per_minute[resource] = _get_per_minute(resource) - made[resource]
			spare.append(building)
		building.worker_count = before
	return spare


func _lasts_without(resource: ResourceDef, made: Dictionary[ResourceDef, float]) -> bool:
	return not _is_missing(resource) \
			and _lasts(resource, _get_per_minute(resource) - made[resource])


func _is_open(building: BuildingInstance) -> bool:
	return _orders == null or _orders.is_managed(building)


func _start_plan(known: Array[Shortages.Shortage]) -> void:
	_per_minute.clear()
	_missing.clear()
	for shortage in known:
		_missing[shortage.resource] = shortage.missing


func _plan(known: Array[Shortages.Shortage], idle: int,
		least_empty: float) -> Array[BuildingInstance]:
	var planned: Array[BuildingInstance] = []
	_least_empty = least_empty
	if idle <= 0:
		return planned
	_start_plan(known)
	var jobs: Dictionary[BuildingInstance, Job] = {}
	for building in _settlement.buildings.get_workplaces():
		if _is_open(building) and _settlement.goods.get_products(building).any(_has_use):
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
		if _is_missing(resource) \
				or not _lasts(resource, _get_per_minute(resource) - job.used[resource]):
			return NO_USE
	var use := NO_USE
	for resource in job.made:
		var empty_share := _get_empty_share(resource)
		if _is_missing(resource):
			use = maxf(use, URGENT + empty_share)
		elif empty_share > _least_empty:
			use = maxf(use, empty_share)
	return use


# With that much more or less every minute, without what the player keeps.
func _lasts(resource: ResourceDef, per_minute: float) -> bool:
	var there := _settlement.storage.get_amount(resource.id) \
			- _settlement.reserves.get_kept(resource)
	return per_minute >= 0.0 or there >= -per_minute * _rules.lasting_minutes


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
