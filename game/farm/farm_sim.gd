class_name FarmSim
extends RefCounted
## Rules and state of one settlement: its fields, farmsteads, lumber camps,
## workers, and the forests and ruins around them. Has no nodes, input or
## drawing, so it can run headless in tests and be displayed by any view.

## Resources, land, buildings, workers or unlocks changed.
signal changed
signal harvested(hex: Vector2i, by_worker: bool)
signal chopped(hex: Vector2i)
signal ruins_explored(hex: Vector2i)
## The player clicked this land and it grew a little.
signal worked(hex: Vector2i)

var balance: FarmBalance

var food := 0
var wood := 0
var settlement_hex: Vector2i
## Growth of each farmland, from 0.0 (bare) to 1.0 (ripe).
var farmland: Dictionary[Vector2i, float] = {}
## Growth of each forest, from 0.0 (just chopped) to 1.0 (fully grown).
var forests: Dictionary[Vector2i, float] = {}
## Set of hexes with unexplored ruins.
var ruins: Dictionary[Vector2i, bool] = {}
## Set of hexes with a farmstead.
var farmsteads: Dictionary[Vector2i, bool] = {}
var lumber_camps: Dictionary[Vector2i, LumberCamp] = {}
var are_lumber_camps_unlocked := false

var worker_count: int:
	get:
		return _worker_cooldowns.size()

var _terrain: TerrainMap
# Seconds until each worker can harvest again.
var _worker_cooldowns: Array[float] = []
# Where workers resume looking for ripe farmland, so every field gets a turn.
var _next_field := 0


func _init(terrain: TerrainMap, layout: StartingLayout, farm_balance: FarmBalance) -> void:
	_terrain = terrain
	balance = farm_balance
	settlement_hex = layout.settlement_hex
	farmland[layout.field_hex] = 0.0
	ruins = layout.ruins.duplicate()
	for hex in terrain.forests:
		forests[hex] = 1.0


## Advances growth, workers and lumber camps. Call with a fixed timestep.
func tick(delta: float) -> void:
	for hex in farmland:
		if has_farmstead_in_reach(hex):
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


# --- Gathering by hand ---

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


## Harvests by hand, after which the farmland has to grow again.
## Returns false if there is nothing ripe on [param hex].
func harvest(hex: Vector2i) -> bool:
	return _harvest(hex, false)


## Chops a fully grown forest by hand, after which it has to grow back.
func chop(hex: Vector2i) -> bool:
	return can_reach_forest(hex) and _chop(hex)


func is_ripe(hex: Vector2i) -> bool:
	return farmland.has(hex) and farmland[hex] >= 1.0


## Food one harvest gives, or would give if [param hex] were farmland.
func get_food_per_harvest(hex: Vector2i) -> int:
	return balance.get_soil_food(_terrain.soil[hex])


## Forests can only be worked by hand within reach of a lumber camp.
func can_reach_forest(hex: Vector2i) -> bool:
	return forests.has(hex) and _is_in_reach_of(lumber_camps.keys(), hex, balance.camp_reach)


# --- Ruins ---

## Someone has to go and look, so exploring needs a first worker.
func can_explore_ruins() -> bool:
	return worker_count > 0


func explore_ruins(hex: Vector2i) -> bool:
	if not ruins.has(hex) or not can_explore_ruins():
		return false
	ruins.erase(hex)
	food += balance.ruins_food
	wood += balance.ruins_wood
	are_lumber_camps_unlocked = true
	ruins_explored.emit(hex)
	changed.emit()
	return true


# --- Farmsteads ---

## Farmland only grows on its own within reach of a farmstead.
func has_farmstead_in_reach(hex: Vector2i) -> bool:
	return _is_in_reach_of(farmsteads.keys(), hex, balance.farmstead_reach)


func get_farmstead_cost() -> int:
	if farmsteads.is_empty():
		return balance.first_farmstead_cost
	return _scaled_cost(
			balance.farmstead_base_cost, balance.farmstead_cost_growth, farmsteads.size() - 1)


func get_farmstead_wood_cost() -> int:
	return _scaled_wood_cost(
			balance.farmstead_base_wood_cost, balance.farmstead_cost_growth, farmsteads.size())


func can_afford_farmstead() -> bool:
	return food >= get_farmstead_cost() and wood >= get_farmstead_wood_cost()


## Open ground anywhere, except that the first farmstead has to reach the
## starting field, or it would have nothing to do.
func can_place_farmstead(hex: Vector2i) -> bool:
	if not _is_free(hex) or forests.has(hex):
		return false
	return not farmsteads.is_empty() \
			or _is_in_reach_of(farmland.keys(), hex, balance.farmstead_reach)


func get_farmstead_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_farmstead)


func buy_farmstead_at(hex: Vector2i) -> bool:
	if not can_afford_farmstead() or not can_place_farmstead(hex):
		return false
	food -= get_farmstead_cost()
	wood -= get_farmstead_wood_cost()
	farmsteads[hex] = true
	changed.emit()
	return true


# --- Farmland ---

## Free hexes next to any farmstead or farmland.
func get_expansion_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if farmsteads.is_empty():
		return result
	var seen: Dictionary[Vector2i, bool] = {}
	var owned := farmsteads.keys()
	owned.append_array(farmland.keys())
	for hex in owned:
		for neighbor in HexMath.neighbors(hex):
			if seen.has(neighbor):
				continue
			seen[neighbor] = true
			if _is_free(neighbor):
				result.append(neighbor)
	return result


## The price follows the average number of fields per farmstead, so another
## farmstead makes every further field cheaper.
func get_farmland_cost() -> int:
	var fields_per_farmstead := (farmland.size() - 1.0) / maxi(farmsteads.size(), 1)
	return _scaled_cost(
			balance.farmland_base_cost, balance.farmland_cost_growth, fields_per_farmstead)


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


# --- Workers ---

func get_worker_cost() -> int:
	return _scaled_cost(balance.worker_base_cost, balance.worker_cost_growth, worker_count)


func get_worker_wood_cost() -> int:
	return _scaled_wood_cost(
			balance.worker_base_wood_cost, balance.worker_cost_growth, worker_count)


func can_hire_worker() -> bool:
	return not farmsteads.is_empty() and food >= get_worker_cost() \
			and wood >= get_worker_wood_cost()


func hire_worker() -> bool:
	if not can_hire_worker():
		return false
	food -= get_worker_cost()
	wood -= get_worker_wood_cost()
	_worker_cooldowns.append(balance.worker_harvest_seconds)
	changed.emit()
	return true


# --- Lumber camps ---

func get_lumber_camp_cost() -> int:
	return _scaled_cost(balance.camp_base_cost, balance.camp_cost_growth, lumber_camps.size())


func get_lumber_camp_wood_cost() -> int:
	return _scaled_wood_cost(
			balance.camp_base_wood_cost, balance.camp_cost_growth, lumber_camps.size())


func can_afford_lumber_camp() -> bool:
	return are_lumber_camps_unlocked and food >= get_lumber_camp_cost() \
			and wood >= get_lumber_camp_wood_cost()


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


# --- Shared rules ---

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


func _is_free(hex: Vector2i) -> bool:
	return _terrain.soil.has(hex) and hex != settlement_hex and not farmland.has(hex) \
			and not farmsteads.has(hex) and not lumber_camps.has(hex) and not ruins.has(hex)


func _is_in_reach_of(sources: Array[Vector2i], hex: Vector2i, reach: int) -> bool:
	for source in sources:
		if HexMath.distance(source, hex) <= reach:
			return true
	return false


func _scaled_cost(base: int, growth: float, owned: float) -> int:
	return ceili(base * pow(growth, owned))


## The first of every kind costs no wood. Nothing produces wood until the first
## lumber camp stands, so charging for it could leave the player stuck.
func _scaled_wood_cost(base: int, growth: float, owned: int) -> int:
	return 0 if owned == 0 else _scaled_cost(base, growth, owned - 1)


class LumberCamp:
	var hex: Vector2i
	## Seconds until the camp can chop again.
	var cooldown: float
	## Where the camp resumes looking, so every forest gets a turn.
	var next_forest := 0

	func _init(camp_hex: Vector2i, first_cooldown: float) -> void:
		hex = camp_hex
		cooldown = first_cooldown
