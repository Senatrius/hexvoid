class_name OfflineProgress
extends RefCounted
## Works out what a settlement did while the game was closed. Replaying hours
## tick by tick would take far too long, so this uses average production
## instead. That is exact enough because nothing gets built while away.

## More steps track the moment a resource runs out more precisely.
const MAX_STEPS := 5000

var _sim: FarmSim
# Stocks as fractions, so slow production isn't rounded away in every step.
var _food: float
var _wood: float
var _minerals: Dictionary[MineralDefinition, float] = {}


## Advances [param sim] by [param seconds].
static func apply(sim: FarmSim, seconds: float) -> void:
	if seconds > 0.0:
		OfflineProgress.new(sim)._run(seconds)


func _init(sim: FarmSim) -> void:
	_sim = sim
	_food = sim.food
	_wood = sim.wood
	for mineral in sim.balance.minerals:
		_minerals[mineral] = sim.get_mineral_count(mineral)


func _run(seconds: float) -> void:
	var food_per_second := _get_food_per_second()
	var wood_per_second := _get_wood_per_second()
	for hex in _sim.mines:
		var mine := _sim.mines[hex]
		_minerals[mine.mineral] = _minerals.get(mine.mineral, 0.0) + mine.progress
		mine.progress = 0.0

	var step := maxf(seconds / MAX_STEPS, 1.0)
	var remaining := seconds
	while remaining > 0.0:
		var delta := minf(step, remaining)
		remaining -= delta
		_food += food_per_second * delta
		_wood += wood_per_second * delta
		for hex in _sim.mines:
			var mine := _sim.mines[hex]
			_minerals[mine.mineral] += \
					mine.worker_count * delta / _sim.get_mining_seconds(mine.mineral)
		for hex in _sim.craft_buildings:
			_craft(_sim.craft_buildings[hex], delta)

	_grow_land(seconds)
	_sim.set_stocks(floori(_food + 0.0001), floori(_wood + 0.0001), _floor_minerals())


## Fields ripen at a fixed rate and workers harvest at a fixed rate. Whichever
## is slower decides. Fields in reach of several farmsteads are only used once.
func _get_food_per_second() -> float:
	var unharvested: Dictionary[Vector2i, float] = {}
	for hex in _sim.farmland:
		unharvested[hex] = 1.0 / _sim.get_grow_seconds()
	var food := 0.0
	for hex in _sim.farmsteads:
		var fields := _sim.get_fields_in_farmstead_reach(hex)
		var share := _take_share(unharvested, fields,
				_sim.farmsteads[hex].worker_count / _sim.get_harvest_seconds())
		for field in fields:
			food += unharvested[field] * share * _sim.get_food_per_harvest(field)
			unharvested[field] *= 1.0 - share
	return food


func _get_wood_per_second() -> float:
	var unchopped: Dictionary[Vector2i, float] = {}
	for hex in _sim.forests:
		unchopped[hex] = 1.0 / _sim.balance.forest_regrow_seconds
	var wood := 0.0
	for hex in _sim.lumber_camps:
		var trees := _sim.get_forests_in_camp_reach(hex)
		var share := _take_share(unchopped, trees,
				_sim.lumber_camps[hex].worker_count / _sim.get_chop_seconds())
		for tree in trees:
			wood += unchopped[tree] * share * _sim.get_wood_per_chop()
			unchopped[tree] *= 1.0 - share
	return wood


## The share of what grows on [param hexes] that workers can keep up with.
func _take_share(growth: Dictionary[Vector2i, float], hexes: Array[Vector2i],
		jobs_per_second: float) -> float:
	var available := 0.0
	for hex in hexes:
		available += growth[hex]
	return 0.0 if available == 0.0 else minf(jobs_per_second / available, 1.0)


func _craft(building: FarmSim.CraftBuilding, delta: float) -> void:
	var definition := building.definition
	var amount := building.worker_count * delta / _sim.get_craft_seconds(definition)
	if definition.food_per_product > 0:
		amount = minf(amount, _food / definition.food_per_product)
	if definition.wood_per_product > 0:
		amount = minf(amount, _wood / definition.wood_per_product)
	for mineral in definition.minerals_per_product:
		amount = minf(amount, _minerals.get(mineral, 0.0) / definition.minerals_per_product[mineral])
	if amount <= 0.0:
		return
	_food -= amount * definition.food_per_product
	_wood -= amount * definition.wood_per_product
	for mineral in definition.minerals_per_product:
		_minerals[mineral] -= amount * definition.minerals_per_product[mineral]
	building.progress += amount
	var finished := floori(building.progress + 0.0001)
	building.progress = maxf(building.progress - finished, 0.0)
	_sim.add_products(definition, finished)


func _grow_land(seconds: float) -> void:
	for hex in _sim.farmland:
		if _sim.has_farmstead_in_reach(hex):
			_sim.farmland[hex] = minf(_sim.farmland[hex] + seconds / _sim.get_grow_seconds(), 1.0)
	for hex in _sim.forests:
		_sim.forests[hex] = minf(
				_sim.forests[hex] + seconds / _sim.balance.forest_regrow_seconds, 1.0)


func _floor_minerals() -> Dictionary[MineralDefinition, int]:
	var result: Dictionary[MineralDefinition, int] = {}
	for mineral in _minerals:
		result[mineral] = floori(_minerals[mineral] + 0.0001)
	return result
