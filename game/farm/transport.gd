class_name Transport
extends RefCounted
## Roads and the ways carriers walk. Roads aren't built: every trip wears the
## hexes it crosses, worn hexes become road, and roads nobody uses fade back.
## Ways prefer roads, so they merge on their own. No nodes, so it runs headless.

## Hexes became road or stopped being road.
signal roads_changed

var balance: FarmBalance
## Seconds this settlement has run, by which wear fades.
var clock := 0.0
## Set of hexes worn enough to count as road.
var roads: Dictionary[Vector2i, bool] = {}
## Roads that are there whatever the traffic, such as an old road.
var lasting_roads: Dictionary[Vector2i, bool] = {}

# Wear when it was last added to, and when that was. Faded when read.
var _wear: Dictionary[Vector2i, float] = {}
var _worn_at: Dictionary[Vector2i, float] = {}


func _init(farm_balance: FarmBalance) -> void:
	balance = farm_balance


func get_wear(hex: Vector2i) -> float:
	if not _wear.has(hex):
		return 0.0
	return _wear[hex] * exp(-(clock - _worn_at[hex]) / _get_fade_seconds())


## One carrier walked over [param hexes].
func wear(hexes: Array[Vector2i]) -> void:
	var has_changed := false
	for hex in hexes:
		_set_wear(hex, get_wear(hex) + 1.0)
		if not roads.has(hex) and _wear[hex] >= balance.road_wear:
			roads[hex] = true
			has_changed = true
	if has_changed:
		roads_changed.emit()


func add_lasting_roads(hexes: Array[Vector2i]) -> void:
	for hex in hexes:
		lasting_roads[hex] = true
		roads[hex] = true
	if not hexes.is_empty():
		roads_changed.emit()


## Turns roads nobody walks any more back into land. Cheap enough to call often.
func fade_unused_roads() -> void:
	var faded := roads.keys().filter(func(hex: Vector2i) -> bool:
		return get_wear(hex) < balance.road_wear and not lasting_roads.has(hex))
	for hex: Vector2i in faded:
		roads.erase(hex)
	if not faded.is_empty():
		roads_changed.emit()


## For time away: [param passes_per_second] says how often each hex is walked
## over. Wear moves towards where that traffic would keep it.
func settle(passes_per_second: Dictionary[Vector2i, float], seconds: float) -> void:
	var settled := get_settled_wear(passes_per_second, seconds)
	clock += seconds
	roads.clear()
	roads.merge(lasting_roads)
	for hex in settled:
		_set_wear(hex, settled[hex])
		if settled[hex] >= balance.road_wear:
			roads[hex] = true
	roads_changed.emit()


## The wear [method settle] would leave, without changing anything.
func get_settled_wear(passes_per_second: Dictionary[Vector2i, float],
		seconds: float) -> Dictionary[Vector2i, float]:
	var fade := exp(-seconds / _get_fade_seconds())
	var result: Dictionary[Vector2i, float] = {}
	for hex in _wear:
		result[hex] = get_wear(hex) * fade
	for hex in passes_per_second:
		var steady := passes_per_second[hex] * _get_fade_seconds()
		result[hex] = steady + (result.get(hex, 0.0) - steady) * fade
	return result


## The cheapest way from [param from] to [param to], both included, or an empty
## array. [param get_step_cost] gives the cost of entering a hex, or INF where
## nothing can walk.
func find_way(from: Vector2i, to: Vector2i, get_step_cost: Callable) -> Array[Vector2i]:
	var open := {from: 0.0}
	var came_from: Dictionary[Vector2i, Vector2i] = {}
	var cost_so_far: Dictionary[Vector2i, float] = {from: 0.0}
	var cheapest_step := 1.0 / balance.road_speed
	while not open.is_empty():
		var current: Vector2i = open.keys()[0]
		for hex: Vector2i in open:
			if open[hex] < open[current]:
				current = hex
		open.erase(current)
		if current == to:
			var way: Array[Vector2i] = [to]
			while way[0] != from:
				way.push_front(came_from[way[0]])
			return way
		for neighbor in HexMath.neighbors(current):
			var step: float = get_step_cost.call(neighbor)
			if is_inf(step):
				continue
			var cost: float = cost_so_far[current] + step
			if cost < cost_so_far.get(neighbor, INF):
				cost_so_far[neighbor] = cost
				came_from[neighbor] = current
				open[neighbor] = cost + HexMath.distance(neighbor, to) * cheapest_step
	return []


func to_save_data() -> Dictionary:
	var wear_data := {}
	for hex in _wear:
		var amount := get_wear(hex)
		# Wear this low can never make a road again.
		if amount > 0.01:
			wear_data[hex] = amount
	return {"clock": clock, "wear": wear_data, "roads": roads.keys()}


func load_save_data(data: Dictionary) -> void:
	clock = data.get("clock", 0.0)
	var wear_data: Dictionary = data.get("wear", {})
	for hex: Vector2i in wear_data:
		_set_wear(hex, wear_data[hex])
	for hex: Vector2i in data.get("roads", []):
		roads[hex] = true


func _set_wear(hex: Vector2i, amount: float) -> void:
	_wear[hex] = amount
	_worn_at[hex] = clock


func _get_fade_seconds() -> float:
	return balance.road_fade_minutes * 60.0
