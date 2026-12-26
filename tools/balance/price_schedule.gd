class_name PriceSchedule extends RefCounted
## Decides prices by playing. The game is split into stages. What belongs to a stage is
## held back until it begins; then its price becomes a share of what the player could
## have by now, and the game goes on with that price. So every price builds on the ones
## before it.
##
## "Could have" is the stock plus everything spent since the stage before, up to the
## storage cap. The stock alone would mislead: a good player spends all of it, so
## prices would sink to nothing.

class Stage:
	var hour: float
	## Share of what the player could have, by the id of a building or discovery.
	var shares: Dictionary
	## The same, once the stage began.
	var could_have: Dictionary[StringName, float] = {}

	func _init(begins_at: float, shares_by_id: Dictionary) -> void:
		hour = begins_at
		shares = shares_by_id

## The prices decided so far, by id.
var prices: Dictionary[String, Dictionary] = {}

var _run: SimulatedRun
# What was there before, to put back at the end.
var _old_prices: Dictionary[DataDef, Dictionary] = {}
var _stages: Array[Stage] = []
var _started: Array[Stage] = []
# Since the last stage began.
var _spent: Dictionary[StringName, float] = {}


func _init(run: SimulatedRun) -> void:
	_run = run
	_stages = _make_stages()
	for stage in _stages:
		for id: String in stage.shares:
			run.player.held_back[id] = true
	run.player.bought.connect(_on_bought)
	run.ticked.connect(_check)


## Definitions are shared by the whole program, so the changes have to be undone.
func restore() -> void:
	for def in _old_prices:
		_set_price(def, _old_prices[def])


func print_prices() -> void:
	print("Suggested prices:")
	for id in prices:
		print("  %s: %s" % [id, ", ".join(prices[id].keys().map(
				func(resource: ResourceDef) -> String:
					return "%s %d" % [resource.id, prices[id][resource]]))])
	var open: Array = []
	for stage: Stage in _stages + _started:
		open.append_array(stage.shares.keys())
	print("Never came within reach: ", ", ".join(open))


## Hours played, for a first settlement of 20 to 25 of them. Most stages begin right
## after a break, when stocks are full.
##
## A staircase: something that opens a stage costs more than the camp can hold (above
## 1.0), so it takes a new storehouse or two. What it opens up then comes quickly.
static func _make_stages() -> Array[Stage]:
	return [
		Stage.new(5.0 / 60.0, {"lumber_yard": 0.3}),
		Stage.new(10.0 / 60.0, {"hut": 0.3}),
		Stage.new(20.0 / 60.0, {"seed_house": 0.3, "workshop": 0.3}),
		Stage.new(45.0 / 60.0, {"library": 0.3, "sawmill": 0.3}),
		Stage.new(1.25, {"hunting": 0.4, "hunting_cabin": 0.3, "carpentry": 0.5}),
		Stage.new(1.75, {"house": 0.4, "watchtower": 0.3}),
		Stage.new(2.0, {"prospecting": 0.3, "mines": 0.3}),
		Stage.new(2.75, {"metalworking": 1.4}),
		Stage.new(3.75, {"forestry": 0.5, "roads": 0.5, "herding": 0.5}),
		Stage.new(5.0, {"forge": 1.3}),
		Stage.new(5.75, {"bronze_smithing": 0.5, "trading": 0.4, "foresters_lodge": 0.5,
				"insulation": 0.4}),
		Stage.new(7.0, {"iron_smithing": 1.4}),
		Stage.new(8.0, {"land_management": 1.4, "glassblowing": 1.4}),
		Stage.new(8.75, {"estate": 0.6, "dry_farming": 0.4, "terraces": 0.4,
				"sand_pit": 0.3, "glassworks": 0.5}),
		Stage.new(10.0, {"construction": 1.4, "inn": 0.6}),
		Stage.new(11.0, {"deep_mining": 1.4}),
		Stage.new(11.75, {"deep_mine": 0.6, "supply_routes": 0.4, "salting": 0.4}),
		Stage.new(12.0, {"astronomy": 1.4, "star_circle": 0.6}),
		Stage.new(12.75, {"engineering": 1.4}),
		Stage.new(14.0, {"goldsmithing": 1.4}),
		Stage.new(14.75, {"goldsmith": 0.6, "timber_yard": 0.6, "star_metal": 0.8}),
		Stage.new(15.75, {"education": 1.4, "university": 0.7}),
		Stage.new(16.5, {"optics": 1.4, "observatory": 0.7}),
		Stage.new(17.0, {"architecture": 1.8}),
		Stage.new(20.0, {"lighthouse": 1.4}),
	]


func _on_bought(wish: Wish) -> void:
	for resource in wish.cost:
		_spent[resource.id] = _spent.get(resource.id, 0.0) + wish.cost[resource]


func _check() -> void:
	while not _stages.is_empty() and _run.played >= _stages[0].hour:
		var stage: Stage = _stages.pop_front()
		var storage := _run.world.current.storage
		for resource: ResourceDef in _run.world.catalog.resources.values():
			stage.could_have[resource.id] = minf(storage.get_capacity(resource),
					storage.get_amount(resource.id) + _spent.get(resource.id, 0.0))
		_spent.clear()
		_started.append(stage)
	for stage in _started:
		for id: String in stage.shares.keys():
			if _price(id, stage):
				stage.shares.erase(id)
				_run.player.held_back.erase(id)


# False while something it costs hasn't been seen yet, so there is nothing to go by.
func _price(id: String, stage: Stage) -> bool:
	var catalog := _run.world.catalog
	var def: DataDef = catalog.buildings.get(StringName(id),
			catalog.discoveries.get(StringName(id)))
	var is_first: bool = def is BuildingDef and not def.first_cost.is_empty()
	var old: Dictionary[ResourceDef, float] = def.first_cost if is_first else def.cost
	var storage := _run.world.current.storage
	if not storage.is_known(old) or not _run.world.discoveries.allow(def):
		return false
	var price: Dictionary[ResourceDef, float] = {}
	for resource in old:
		var could_have := maxf(stage.could_have[resource.id], storage.get_amount(resource.id))
		# Seen for the first time only a moment ago: wait until there is some.
		if could_have < 10.0:
			return false
		price[resource] = round_nicely(could_have * stage.shares[id])
	_old_prices[def] = old
	_set_price(def, price)
	prices[id] = price
	return true


# Where the first one has its own price, that is the one meant.
static func _set_price(def: DataDef, price: Dictionary[ResourceDef, float]) -> void:
	if def is BuildingDef and not def.first_cost.is_empty():
		def.first_cost = price
	else:
		def.cost = price


## Two digits, from 30 up in steps of five: 1234 becomes 1200 and 6789 becomes 7000.
static func round_nicely(amount: float) -> float:
	if amount < 10.0:
		return maxf(roundf(amount), 1.0)
	var digit := pow(10.0, floorf(log(amount) / log(10.0)) - 1.0)
	return roundf(amount / digit / 5.0) * 5.0 * digit if amount / digit >= 30.0 \
			else roundf(amount / digit) * digit
