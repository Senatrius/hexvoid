class_name FarmSim
extends RefCounted
## Rules and state of one farmstead, its lumber camps and the land around them.
## Has no nodes, input or drawing, so it can run headless in tests and be
## displayed by any view.

## Food, wood, land, buildings or workers changed.
signal changed
signal harvested(hex: Vector2i, by_worker: bool)
signal chopped(hex: Vector2i)
## The player clicked this land and it grew a little.
signal worked(hex: Vector2i)

var balance: FarmBalance

var food := 0
var wood := 0
var has_farmstead := false
var farmstead_hex := Vector2i.ZERO
## Growth of each farmland, from 0.0 (bare) to 1.0 (ripe).
var farmland: Dictionary[Vector2i, float] = {}
## Growth of each forest, from 0.0 (just chopped) to 1.0 (fully grown).
var forests: Dictionary[Vector2i, float] = {}

var lumber_camps: Dictionary[Vector2i, LumberCamp] = {}

var worker_count: int:
	get:
		return _worker_cooldowns.size()

var _terrain: TerrainMap
# Seconds until each worker can harvest again.
var _worker_cooldowns: Array[float] = []
# Where workers resume looking for ripe farmland, so every field gets a turn.
var _next_field := 0


func _init(terrain: TerrainMap, farm_balance: FarmBalance) -> void:
	_terrain = terrain
	balance = farm_balance
	for hex in terrain.forests:
		forests[hex] = 1.0


## Advances growth and workers. Call with a fixed timestep.
func tick(delta: float) -> void:
	for hex in farmland:
		farmland[hex] = minf(farmland[hex] + delta / balance.grow_seconds, 1.0)
	for hex in forests:
		forests[hex] = minf(forests[hex] + delta / balance.forest_regrow_seconds, 1.0)
	for i in _worker_cooldowns.size():
		_worker_cooldowns[i] -= delta
		if _worker_cooldowns[i] > 0.0:
			continue
		if _harvest_next_ripe_field():
			_worker_cooldowns[i] += balance.worker_harvest_seconds
		else:
			_worker_cooldowns[i] = 0.0
	for hex in lumber_camps:
		var camp := lumber_camps[hex]
		camp.cooldown -= delta
		if camp.cooldown > 0.0:
			continue
		if _chop_next_grown_forest(camp):
			camp.cooldown += balance.camp_chop_seconds
		else:
			camp.cooldown = 0.0


func can_place_farmstead(hex: Vector2i) -> bool:
	return not has_farmstead and _terrain.soil.has(hex) and not forests.has(hex)


func place_farmstead(hex: Vector2i) -> bool:
	if not can_place_farmstead(hex):
		return false
	has_farmstead = true
	farmstead_hex = hex
	changed.emit()
	return true


## Free hexes next to the farmstead or to farmland it already owns.
func get_expansion_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not has_farmstead:
		return result
	var seen: Dictionary[Vector2i, bool] = {}
	var owned: Array[Vector2i] = [farmstead_hex]
	owned.append_array(farmland.keys())
	for hex in owned:
		for neighbor in HexMath.neighbors(hex):
			if seen.has(neighbor):
				continue
			seen[neighbor] = true
			if _is_free(neighbor):
				result.append(neighbor)
	return result


func get_farmland_cost() -> int:
	if farmland.is_empty():
		return 0
	return _scaled_cost(
			balance.farmland_base_cost, balance.farmland_cost_growth, farmland.size() - 1)


func can_buy_farmland() -> bool:
	return food >= get_farmland_cost() and not get_expansion_hexes().is_empty()


## Turns a free hex into farmland. A forest standing there is cleared for good
## and gives wood, less if it was still growing back.
func buy_farmland_at(hex: Vector2i) -> bool:
	if not can_buy_farmland() or not get_expansion_hexes().has(hex):
		return false
	food -= get_farmland_cost()
	farmland[hex] = 0.0
	if forests.has(hex):
		wood += floori(balance.wood_from_clearing * forests[hex])
		forests.erase(hex)
	changed.emit()
	return true


func get_worker_cost() -> int:
	return _scaled_cost(balance.worker_base_cost, balance.worker_cost_growth, worker_count)


func get_worker_wood_cost() -> int:
	return _scaled_cost(balance.worker_base_wood_cost, balance.worker_cost_growth, worker_count)


func can_hire_worker() -> bool:
	return not farmland.is_empty() and food >= get_worker_cost() and wood >= get_worker_wood_cost()


func hire_worker() -> bool:
	if not can_hire_worker():
		return false
	food -= get_worker_cost()
	wood -= get_worker_wood_cost()
	_worker_cooldowns.append(balance.worker_harvest_seconds)
	changed.emit()
	return true


func is_ripe(hex: Vector2i) -> bool:
	return farmland.has(hex) and farmland[hex] >= 1.0


## One click on farmland or a reachable forest: it grows by a fixed share, and
## is harvested or chopped right away if that makes it fully grown.
func work(hex: Vector2i) -> bool:
	if farmland.has(hex):
		farmland[hex] = _grow_by_click(farmland[hex], balance.farmland_clicks)
		worked.emit(hex)
		harvest(hex)
		return true
	if can_reach_forest(hex):
		forests[hex] = _grow_by_click(forests[hex], balance.forest_clicks)
		worked.emit(hex)
		chop(hex)
		return true
	return false


## Food one harvest gives, or would give if [param hex] were farmland.
func get_food_per_harvest(hex: Vector2i) -> int:
	return balance.get_soil_food(_terrain.soil[hex])


## Harvests by hand, after which the farmland has to grow again.
## Returns false if there is nothing ripe on [param hex].
func harvest(hex: Vector2i) -> bool:
	return _harvest(hex, false)


## Working a forest by hand needs it to be next to the farmstead or farmland,
## or within reach of a lumber camp.
func can_reach_forest(hex: Vector2i) -> bool:
	if not forests.has(hex):
		return false
	for camp_hex in lumber_camps:
		if HexMath.distance(camp_hex, hex) <= balance.camp_reach:
			return true
	for neighbor in HexMath.neighbors(hex):
		if farmland.has(neighbor) or (has_farmstead and neighbor == farmstead_hex):
			return true
	return false


## Chops a fully grown forest by hand, after which it has to grow back.
func chop(hex: Vector2i) -> bool:
	return can_reach_forest(hex) and _chop(hex)


func get_lumber_camp_cost() -> int:
	return _scaled_cost(balance.camp_base_cost, balance.camp_cost_growth, lumber_camps.size())


func get_lumber_camp_wood_cost() -> int:
	return _scaled_cost(balance.camp_base_wood_cost, balance.camp_cost_growth, lumber_camps.size())


func can_afford_lumber_camp() -> bool:
	return has_farmstead and food >= get_lumber_camp_cost() and wood >= get_lumber_camp_wood_cost()


## Camps stand on open ground anywhere on the map, near at least one forest.
func can_place_lumber_camp(hex: Vector2i) -> bool:
	return _is_free(hex) and not forests.has(hex) and not get_forests_in_camp_reach(hex).is_empty()


func get_lumber_camp_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_lumber_camp)


## Forests a camp on [param camp_hex] works, or would work if built there.
func get_forests_in_camp_reach(camp_hex: Vector2i) -> Array[Vector2i]:
	return HexMath.hexes_in_range(camp_hex, balance.camp_reach).filter(
			func(hex: Vector2i) -> bool: return forests.has(hex))


func buy_lumber_camp_at(hex: Vector2i) -> bool:
	if not can_afford_lumber_camp() or not can_place_lumber_camp(hex):
		return false
	food -= get_lumber_camp_cost()
	wood -= get_lumber_camp_wood_cost()
	lumber_camps[hex] = LumberCamp.new(hex, balance.camp_chop_seconds)
	changed.emit()
	return true


func _chop(hex: Vector2i) -> bool:
	if forests[hex] < 1.0:
		return false
	forests[hex] = 0.0
	wood += balance.wood_per_chop
	chopped.emit(hex)
	changed.emit()
	return true


func _chop_next_grown_forest(camp: LumberCamp) -> bool:
	var hexes := get_forests_in_camp_reach(camp.hex)
	for step in hexes.size():
		var index := (camp.next_forest + step) % hexes.size()
		if _chop(hexes[index]):
			camp.next_forest = (index + 1) % hexes.size()
			return true
	return false


func _grow_by_click(growth: float, clicks_to_grow: int) -> float:
	var result := growth + 1.0 / clicks_to_grow
	# Adding fractions can end just short of 1.0, which would cost an extra click.
	return 1.0 if result > 0.9999 else result


func _harvest(hex: Vector2i, by_worker: bool) -> bool:
	if not is_ripe(hex):
		return false
	farmland[hex] = 0.0
	food += get_food_per_harvest(hex)
	harvested.emit(hex, by_worker)
	changed.emit()
	return true


func _harvest_next_ripe_field() -> bool:
	var hexes := farmland.keys()
	for step in hexes.size():
		var index := (_next_field + step) % hexes.size()
		if _harvest(hexes[index], true):
			_next_field = (index + 1) % hexes.size()
			return true
	return false


func _is_free(hex: Vector2i) -> bool:
	return _terrain.soil.has(hex) and hex != farmstead_hex \
			and not farmland.has(hex) and not lumber_camps.has(hex)


func _scaled_cost(base: int, growth: float, owned: int) -> int:
	return ceili(base * pow(growth, owned))


class LumberCamp:
	var hex: Vector2i
	## Seconds until the camp can chop again.
	var cooldown: float
	## Where the camp resumes looking, so every forest gets a turn.
	var next_forest := 0

	func _init(camp_hex: Vector2i, first_cooldown: float) -> void:
		hex = camp_hex
		cooldown = first_cooldown
