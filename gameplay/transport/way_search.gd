class_name WaySearch extends RefCounted
## Finds the quickest ways from anywhere to one place. Spreads out from there and
## remembers what it found, so many ways to the same place take hardly longer than one.

var _destination: Vector2i
# Takes a hex, returns what stepping onto it costs. INF where nobody can walk.
var _get_step_cost: Callable
# What the way from a hex to the destination costs, and where it goes on.
var _costs: Dictionary[Vector2i, float] = {}
var _next: Dictionary[Vector2i, Vector2i] = {}
var _finished: Dictionary[Vector2i, bool] = {}
# Hexes to go on from, each with its cost. The cheapest last, where taking it is cheap.
var _open: Array[Array] = []


func _init(destination: Vector2i, get_step_cost: Callable) -> void:
	_destination = destination
	_get_step_cost = get_step_cost
	_costs[destination] = 0.0
	_open.append([0.0, destination])


## Both ends included. Empty if there is no way.
func find(from: Vector2i) -> Array[Vector2i]:
	while not _finished.has(from) and not _open.is_empty():
		_spread()
	var way: Array[Vector2i] = []
	if not _finished.has(from):
		return way
	way.append(from)
	while way.back() != _destination:
		way.append(_next[way.back()])
	return way


## Of a way that was found.
func get_cost(from: Vector2i) -> float:
	return _costs[from]


func _spread() -> void:
	var hex: Vector2i = _open.pop_back()[1]
	if _finished.has(hex):
		return
	_finished[hex] = true
	# Someone may start where nobody can walk through, such as in a building.
	var step: float = _get_step_cost.call(hex)
	if is_inf(step):
		return
	var cost := _costs[hex] + step
	for near in HexMath.neighbors(hex):
		if cost < _costs.get(near, INF):
			_costs[near] = cost
			_next[near] = hex
			var entry := [cost, near]
			_open.insert(_open.bsearch_custom(entry, _is_dearer), entry)


# The hex breaks ties, so the same land always gives the same ways.
static func _is_dearer(a: Array, b: Array) -> bool:
	return a[1] > b[1] if a[0] == b[0] else a[0] > b[0]
