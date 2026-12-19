class_name OfflineProgress
extends RefCounted
## Works out what a settlement did while the game was closed. Replaying hours
## tick by tick would take far too long, so this uses average production
## instead. That is exact enough because nothing gets built while away.

## More steps track the moment a resource runs out more precisely.
const MAX_STEPS := 5000

## Work speeds that production is worked out for. Others lie in between.
const SPEED_STEPS := 20

var _sim: FarmSim
# By ingredient, as fractions, so slow production isn't rounded away in every
# step.
var _stocks: Dictionary = {}


## Advances [param sim] by [param seconds].
static func apply(sim: FarmSim, seconds: float) -> void:
	if seconds > 0.0:
		OfflineProgress.new(sim)._run(seconds)


func _init(sim: FarmSim) -> void:
	_sim = sim
	for ingredient: Variant in [&"food", &"wood"] + sim.balance.minerals \
			+ sim.balance.craft_buildings:
		_stocks[ingredient] = float(sim.get_stock(ingredient))


func _run(seconds: float) -> void:
	# Averages can't follow single carriers, so whatever is waiting arrives now
	# and carriers set an upper limit on what each building sends.
	_sim.deliver_everything()
	_sim.find_ways()
	# Roads appear early on and speed carriers up for the rest of the time, so
	# the ways are worked out on the roads that will be there.
	var settled := _sim.transport.get_settled_wear(_get_passes(), seconds)
	for hex in settled:
		if settled[hex] >= _sim.balance.road_wear:
			_sim.transport.roads[hex] = true
	_sim.find_ways()
	var passes := _get_passes()
	for ingredient: Variant in _stocks:
		_stocks[ingredient] = float(_sim.get_stock(ingredient))
	var food_per_second := PackedFloat64Array()
	var wood_per_second := PackedFloat64Array()
	for i in SPEED_STEPS + 1:
		food_per_second.append(_get_food_per_second(float(i) / SPEED_STEPS))
		wood_per_second.append(_get_wood_per_second(float(i) / SPEED_STEPS))
	for hex in _sim.mines:
		var mine := _sim.mines[hex]
		_add(mine.mineral, mine.progress)
		mine.progress = 0.0

	var step := maxf(seconds / MAX_STEPS, 1.0)
	var remaining := seconds
	while remaining > 0.0:
		var delta := minf(step, remaining)
		remaining -= delta
		var speed := _sim.get_work_speed()
		_add(&"food", _at_speed(food_per_second, speed) * delta)
		_add(&"wood", _at_speed(wood_per_second, speed) * delta)
		for hex in _sim.mines:
			var mine := _sim.mines[hex]
			var second_share := _sim.get_second_mineral_share(hex)
			var pieces := minf(mine.worker_count * delta * speed * _sim.get_upgrade_factor(hex)
					/ _sim.get_mining_seconds(mine.mineral),
					_get_carried_per_second(hex) * delta / (1.0 + second_share))
			_add(mine.mineral, pieces)
			if mine.second_mineral != null:
				_add(mine.second_mineral, pieces * second_share)
		_sim.home_supply.consume(_sim.get_all_home_needs(), delta, _get_stock,
				func(ingredient: Variant, amount: int) -> void: _add(ingredient, -amount))
		_craft(delta * speed)

	_grow_land(seconds)
	_sim.transport.settle(passes, seconds)
	for ingredient: Variant in _stocks:
		_sim.set_stock(ingredient, floori(_stocks[ingredient] + 0.0001))
	_sim.changed.emit()


func _get_carried_per_second(hex: Vector2i) -> float:
	return _sim.get_carried_per_minute(hex) / 60.0


# How often per second carriers walk over each hex, taken from what each
# building sends at its current speed.
func _get_passes() -> Dictionary[Vector2i, float]:
	var passes: Dictionary[Vector2i, float] = {}
	for hex in _sim.get_outposts():
		var way := _sim.get_workplace(hex).way
		if way.size() <= 2:
			continue
		var sent := minf(_get_sent_per_second(hex), _get_carried_per_second(hex))
		var trips := sent / _sim.get_carrier_load()
		for step in way.slice(1, way.size() - 1):
			passes[step] = passes.get(step, 0.0) + 2.0 * trips
	return passes


func _get_sent_per_second(hex: Vector2i) -> float:
	return _sim.get_made_per_minute(hex) / 60.0


func _get_stock(ingredient: Variant) -> float:
	return _stocks.get(ingredient, 0.0)


# Gains stop at the cap, whatever was already above it stays.
func _add(ingredient: Variant, amount: float) -> void:
	var stock := _get_stock(ingredient)
	if amount > 0.0:
		amount = maxf(minf(amount, _sim.get_storage(ingredient) - stock), 0.0)
	_stocks[ingredient] = stock + amount


func _at_speed(per_second: PackedFloat64Array, speed: float) -> float:
	var position := speed * SPEED_STEPS
	var below := mini(floori(position), SPEED_STEPS - 1)
	return lerpf(per_second[below], per_second[below + 1], position - below)


## Fields ripen at a fixed rate and workers harvest at a fixed rate. Whichever
## is slower decides. Fields in reach of several farmsteads are only used once.
func _get_food_per_second(speed: float) -> float:
	var unharvested: Dictionary[Vector2i, float] = {}
	for hex in _sim.farmland:
		unharvested[hex] = 1.0 / _sim.get_field_grow_seconds(hex)
	var food := 0.0
	for hex in _sim.farmsteads:
		var jobs := speed * _sim.get_upgrade_factor(hex) * _sim.farmsteads[hex].worker_count \
				* _sim.get_fields_per_trip(hex) / _sim.get_harvest_seconds()
		var taken := _take(unharvested, _sim.get_fields_in_farmstead_reach(hex), jobs)
		var made := 0.0
		for field in taken:
			made += taken[field] * _sim.get_food_per_harvest(field)
		food += minf(made, _get_carried_per_second(hex))
	# Game gets back at a fixed rate and hunters hunt at a fixed rate.
	var game_growth: Dictionary[Vector2i, float] = {}
	for hex in _sim.forests:
		game_growth[hex] = 1.0 / _sim.balance.game_regrow_seconds
	for hex in _sim.hunting_cabins:
		var hunts := speed * _sim.get_upgrade_factor(hex) * _sim.hunting_cabins[hex].worker_count \
				/ _sim.balance.hunt_seconds
		var animals := 0.0
		for taken in _take(game_growth, _sim.get_hunting_grounds(hex), hunts).values():
			animals += taken
		food += minf(animals * _sim.balance.food_per_animal, _get_carried_per_second(hex))
	return food


func _get_wood_per_second(speed: float) -> float:
	var unchopped: Dictionary[Vector2i, float] = {}
	for hex in _sim.forests:
		unchopped[hex] = 1.0 / _sim.get_forest_regrow_seconds(hex)
	var wood := 0.0
	for hex in _sim.lumber_camps:
		var jobs := speed * _sim.get_upgrade_factor(hex) * _sim.lumber_camps[hex].worker_count \
				/ _sim.get_chop_seconds()
		var made := 0.0
		for tree in _take(unchopped, _sim.get_forests_in_camp_reach(hex), jobs).values():
			made += tree * _sim.get_wood_per_chop()
		wood += minf(made, _get_carried_per_second(hex))
	return wood


## How often per second workers gather each of [param hexes], and takes that from
## [param growth]. Workers go round all of them in turn, so a hex that grows
## back fast is still visited only once a round: each hex gets at most an equal
## part, and slow ones leave their unused part to the others.
func _take(growth: Dictionary[Vector2i, float], hexes: Array[Vector2i],
		jobs_per_second: float) -> Dictionary[Vector2i, float]:
	var by_growth := hexes.duplicate()
	by_growth.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return growth[a] < growth[b])
	var taken: Dictionary[Vector2i, float] = {}
	var jobs_left := jobs_per_second
	for i in by_growth.size():
		var hex: Vector2i = by_growth[i]
		var part := minf(growth[hex], jobs_left / (by_growth.size() - i))
		taken[hex] = part
		growth[hex] -= part
		jobs_left -= part
	return taken


## Buildings that need the same scarce ingredient each get a part of it that
## fits what they would use, so none of them takes everything. What homes need
## soon stays in stock.
func _craft(delta: float) -> void:
	var needed := {}
	for hex in _sim.craft_buildings:
		var ingredients := _sim.get_ingredients(_sim.craft_buildings[hex].definition)
		for ingredient: Variant in ingredients:
			needed[ingredient] = needed.get(ingredient, 0.0) \
					+ _get_craft_amount(hex, delta) * ingredients[ingredient]
	var reserve := _sim.get_home_reserve()
	var shares := {}
	for ingredient: Variant in needed:
		shares[ingredient] = _get_share(
				_get_stock(ingredient) - reserve.get(ingredient, 0), needed[ingredient])

	for hex in _sim.craft_buildings:
		var building := _sim.craft_buildings[hex]
		var ingredients := _sim.get_ingredients(building.definition)
		var share := 1.0
		for ingredient: Variant in ingredients:
			share = minf(share, shares[ingredient])
		var amount := _get_craft_amount(hex, delta) * share
		# A full product stops the building, as it does while playing.
		var room := _sim.get_storage(building.definition) - _get_stock(building.definition)
		amount = clampf(amount, 0.0, room / _sim.get_products_per_batch(hex))
		for ingredient: Variant in ingredients:
			_add(ingredient, -amount * ingredients[ingredient])
		building.progress += amount
		var finished := floori(building.progress + 0.0001)
		if finished > 0:
			building.progress = maxf(building.progress - finished, 0.0)
			_add(building.definition, finished * _sim.get_products_per_batch(hex))


## What a building would make if it had all the ingredients it could use.
func _get_craft_amount(hex: Vector2i, delta: float) -> float:
	var building := _sim.craft_buildings[hex]
	return building.worker_count * delta * _sim.get_upgrade_factor(hex) \
			/ _sim.get_craft_seconds(building.definition)


func _get_share(stock: float, needed: float) -> float:
	# Nothing is needed when nobody works there, even if homes are short of it.
	if needed <= 0.0 or needed <= stock:
		return 1.0
	return maxf(stock, 0.0) / needed


func _grow_land(seconds: float) -> void:
	for hex in _sim.farmland:
		if _sim.has_farmstead_in_reach(hex):
			_sim.farmland[hex] = minf(_sim.farmland[hex] + seconds / _sim.get_field_grow_seconds(hex), 1.0)
	for hex in _sim.forests:
		_sim.forests[hex] = minf(
				_sim.forests[hex] + seconds / _sim.get_forest_regrow_seconds(hex), 1.0)
	_sim.regrow_game(seconds)
