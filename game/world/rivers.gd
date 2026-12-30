class_name Rivers extends RefCounted
## Finds where water runs: from the mountains downhill, joining other rivers on the
## way, until it leaves the map. Where it gathers in a hollow, there is a lake.

const COUNT := 5
## Water rises next to mountains, this far from any other water.
const SPRING_DISTANCE := 12
## Shorter ones aren't worth a river.
const MIN_LENGTH := 12
## The first river passes this close to the middle of the map, where camps are.
const CENTER_DISTANCE := 4
## How much lower the land lies at the bottom of the map than at the top, so most
## rivers bring water from the cold to the hot land.
const SOUTH_SLOPE := 1.2
## Small lakes only, or one could swallow the whole middle of the map.
const MAX_LAKE_HEXES := 14

# Hexes water can run over, with how high they lie.
var _heights: Dictionary[Vector2i, float] = {}
# Where water goes from each hex. The map's edge has no entry.
var _next: Dictionary[Vector2i, Vector2i] = {}
# How high water has to stand in a hex to run off.
var _water_levels: Dictionary[Vector2i, float] = {}
var _water: Dictionary[Vector2i, bool] = {}


## [param land] is everything but mountains. Returns the set of hexes under water.
static func find(land: Array[Vector2i], mountains: Dictionary[Vector2i, bool],
		heights: Dictionary[Vector2i, float]) -> Dictionary[Vector2i, bool]:
	var rivers := Rivers.new()
	rivers._tilt(land, heights)
	rivers._find_ways_off(mountains)
	rivers._pick(land, mountains)
	return rivers._water


func _tilt(land: Array[Vector2i], heights: Dictionary[Vector2i, float]) -> void:
	var rows := land.map(func(hex: Vector2i) -> int: return hex.y)
	var top: int = rows.min()
	var row_count: int = maxi(rows.max() - top, 1)
	for hex in land:
		_heights[hex] = heights[hex] - SOUTH_SLOPE * (hex.y - top) / row_count


# Floods the land from the edge inwards, always over the lowest hex next. The way
# the flood came is the way water runs off, so none ever gets stuck.
func _find_ways_off(mountains: Dictionary[Vector2i, bool]) -> void:
	# Lowest last, because taking from the end is cheap. The hex breaks ties.
	var open: Array[Vector2i] = []
	var is_higher := func(a: Vector2i, b: Vector2i) -> bool:
		return a > b if _water_levels[a] == _water_levels[b] \
				else _water_levels[a] > _water_levels[b]
	for hex in _heights:
		if HexMath.neighbors(hex).any(func(near: Vector2i) -> bool:
				return not _heights.has(near) and not mountains.has(near)):
			_water_levels[hex] = _heights[hex]
			open.append(hex)
	open.sort_custom(is_higher)
	while not open.is_empty():
		var hex: Vector2i = open.pop_back()
		for near in HexMath.neighbors(hex):
			if _heights.has(near) and not _water_levels.has(near):
				_water_levels[near] = maxf(_heights[near], _water_levels[hex])
				_next[near] = hex
				open.insert(open.bsearch_custom(near, is_higher), near)


# The longest first, so the others become its side rivers.
func _pick(land: Array[Vector2i], mountains: Dictionary[Vector2i, bool]) -> void:
	var springs := land.filter(func(hex: Vector2i) -> bool:
		return _water_levels.has(hex) and HexMath.neighbors(hex).any(
				func(near: Vector2i) -> bool: return mountains.has(near)))
	for i in COUNT:
		var longest: Array[Vector2i] = []
		for spring in springs:
			var course := _follow(spring)
			if course.size() > longest.size() and _is_far_from_water(spring) \
					and (i > 0 or _passes_center(course)):
				longest = course
		if longest.size() < MIN_LENGTH:
			continue
		for hex in longest:
			_water[hex] = true
		_fill_lake(longest)


# From a hex to the edge of the map or to other water.
func _follow(spring: Vector2i) -> Array[Vector2i]:
	var course: Array[Vector2i] = [spring]
	while _next.has(course.back()) and not _water.has(_next[course.back()]):
		course.append(_next[course.back()])
	return course


func _is_far_from_water(hex: Vector2i) -> bool:
	return _water.keys().all(func(water: Vector2i) -> bool:
		return HexMath.distance(hex, water) >= SPRING_DISTANCE)


static func _passes_center(course: Array[Vector2i]) -> bool:
	return course.any(func(hex: Vector2i) -> bool:
		return HexMath.distance(hex, Vector2i.ZERO) <= CENTER_DISTANCE)


# Fills the deepest hollow along a river, starting with its deepest hexes.
func _fill_lake(course: Array[Vector2i]) -> void:
	var deepest := course[0]
	for hex in course:
		if _get_depth(hex) > _get_depth(deepest):
			deepest = hex
	var shore: Array[Vector2i] = [deepest]
	for i in MAX_LAKE_HEXES:
		var next := deepest
		for hex in shore:
			for near in HexMath.neighbors(hex):
				if _get_depth(near) > 0.0 and not _water.has(near) \
						and (next == deepest or _get_depth(near) > _get_depth(next)):
					next = near
		if next == deepest:
			return
		_water[next] = true
		shore.append(next)


func _get_depth(hex: Vector2i) -> float:
	return _water_levels[hex] - _heights[hex] if _water_levels.has(hex) else 0.0
