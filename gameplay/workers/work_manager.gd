class_name WorkManager extends RefCounted
## Sends people where there is something to do, in every settlement, but only among the
## workplaces that [WorkOrders] leave to it.
##
## Nobody walks back and forth: people only leave work that is of no use any more, only
## for goods the stores have a lot of room for, and after a move everyone stays for a
## while. That is also how long it takes until stocks show what the move did.

var _rules: WorkerRules
# Seconds until it looks at a settlement again, by region.
var _waits: Dictionary[Vector2i, float] = {}
# When people changed their work last, as seconds that are left to wait.
var _rests: Dictionary[Vector2i, float] = {}


func _init(rules: WorkerRules) -> void:
	_rules = rules


func is_known(world: World) -> bool:
	return _rules.bookkeeping == null or world.discoveries.is_made(_rules.bookkeeping)


## Whether anyone there finds their work by themselves.
func is_managing(world: World, settlement: Settlement) -> bool:
	return is_known(world) and settlement.work_orders.is_any_managed()


func tick(world: World, delta: float) -> void:
	for settlement in world.settlements:
		if not is_managing(world, settlement):
			continue
		var region := settlement.region
		_waits[region] = _waits.get(region, 0.0) - delta
		_rests[region] = _rests.get(region, 0.0) - delta
		if _waits[region] > 0.0:
			continue
		_waits[region] = _rules.manage_seconds
		if _manage(world, settlement, _rests[region] <= 0.0):
			_rests[region] = _rules.rest_seconds


## For time away, after a piece of it. [param stocks] are the steady stocks before.
func manage_after(world: World, settlement: Settlement, stocks: Dictionary,
		seconds: float) -> void:
	if is_managing(world, settlement):
		settlement.trends.learn(stocks, seconds)
		_manage(world, settlement, true)


# Returns whether people changed their work. Those without any always get some, and
# those who are wanted for a journey don't have to wait either.
func _manage(world: World, settlement: Settlement, can_move: bool) -> bool:
	var orders := settlement.work_orders
	var idle := settlement.workforce.get_idle_count() - orders.free_count
	if idle == 0 and not can_move:
		return false
	var shortages := Shortages.new(world, _rules, settlement)
	var jobs := JobFinder.new(settlement, shortages, _rules, orders)
	var known := shortages.get_all()
	if idle > 0:
		# What is known about the stocks doesn't count any more afterwards.
		return jobs.employ(known, idle) > 0
	var stalls := Stalls.new(world, settlement).get_all()
	if idle < 0:
		return jobs.release(stalls, -idle) > 0
	return jobs.move(stalls, known) > 0 or jobs.help(known) > 0
