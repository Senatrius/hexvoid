class_name FarmSim
extends RefCounted
## Rules and state of one farmstead. Has no nodes, input or drawing, so it can
## run headless in tests and be displayed by any view.

## Food, farmland or workers changed.
signal changed
signal harvested(hex: Vector2i, by_worker: bool)

enum HarvestMode {
	REGROW, ## Harvesting clears the farmland and it has to grow again.
	STAY_RIPE, ## Grown farmland stays ripe and can be harvested without limit.
}

var balance: FarmBalance
var harvest_mode := HarvestMode.REGROW

var food := 0
var has_farmstead := false
var farmstead_hex := Vector2i.ZERO
## Growth of each farmland, from 0.0 (bare) to 1.0 (ripe).
var farmland: Dictionary[Vector2i, float] = {}

var worker_count: int:
	get:
		return _worker_cooldowns.size()

var _map: Dictionary[Vector2i, bool] = {}
# Seconds until each worker can harvest again.
var _worker_cooldowns: Array[float] = []
# Where workers resume looking for ripe farmland, so every field gets a turn.
var _next_field := 0
var _rng: RandomNumberGenerator


func _init(
		map_hexes: Array[Vector2i],
		farm_balance: FarmBalance,
		rng := RandomNumberGenerator.new(),
) -> void:
	balance = farm_balance
	_rng = rng
	for hex in map_hexes:
		_map[hex] = true


## Advances growth and workers. Call with a fixed timestep.
func tick(delta: float) -> void:
	for hex in farmland:
		farmland[hex] = minf(farmland[hex] + delta / balance.grow_seconds, 1.0)
	for i in _worker_cooldowns.size():
		_worker_cooldowns[i] -= delta
		if _worker_cooldowns[i] > 0.0:
			continue
		if _harvest_next_ripe_field():
			_worker_cooldowns[i] += balance.worker_harvest_seconds
		else:
			_worker_cooldowns[i] = 0.0


func can_place_farmstead(hex: Vector2i) -> bool:
	return not has_farmstead and _map.has(hex)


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


func buy_farmland_at(hex: Vector2i) -> bool:
	if not can_buy_farmland() or not get_expansion_hexes().has(hex):
		return false
	food -= get_farmland_cost()
	farmland[hex] = 0.0
	changed.emit()
	return true


func buy_random_farmland() -> bool:
	if not can_buy_farmland():
		return false
	var options := get_expansion_hexes()
	return buy_farmland_at(options[_rng.randi_range(0, options.size() - 1)])


func get_worker_cost() -> int:
	return _scaled_cost(balance.worker_base_cost, balance.worker_cost_growth, worker_count)


func can_hire_worker() -> bool:
	return not farmland.is_empty() and food >= get_worker_cost()


func hire_worker() -> bool:
	if not can_hire_worker():
		return false
	food -= get_worker_cost()
	_worker_cooldowns.append(balance.worker_harvest_seconds)
	changed.emit()
	return true


func is_ripe(hex: Vector2i) -> bool:
	return farmland.has(hex) and farmland[hex] >= 1.0


## Harvests by hand. Returns false if there is nothing ripe on [param hex].
func harvest(hex: Vector2i) -> bool:
	return _harvest(hex, false)


func _harvest(hex: Vector2i, by_worker: bool) -> bool:
	if not is_ripe(hex):
		return false
	if harvest_mode == HarvestMode.REGROW:
		farmland[hex] = 0.0
	food += balance.food_per_harvest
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
	return _map.has(hex) and hex != farmstead_hex and not farmland.has(hex)


func _scaled_cost(base: int, growth: float, owned: int) -> int:
	return ceili(base * pow(growth, owned))
