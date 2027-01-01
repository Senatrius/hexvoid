class_name WagonWays extends RefCounted
## How wagons get from one region to another, and how long that takes. They go along the
## World road wherever that is faster.

var _map: WorldMap
var _rules: TradeRules
var _scouting: Scouting
# Found ways by start and target, as long as the roads stay as they are.
var _known: Dictionary[Array, Array] = {}
var _paved_count := 0
var _had_boats := false


func _init(map: WorldMap, rules: TradeRules, scouting: Scouting) -> void:
	_map = map
	_rules = rules
	_scouting = scouting


## Both ends included, or none.
func get_way(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if _map.paved.size() != _paved_count or _scouting.has_boats() != _had_boats:
		_paved_count = _map.paved.size()
		_had_boats = _scouting.has_boats()
		_known.clear()
	var way: Array[Vector2i] = []
	if _known.has([from, to]):
		way.assign(_known[[from, to]])
		return way
	way = _map.get_way(from, to, _had_boats) if _map.paved.is_empty() \
			else _map.get_wagon_way(from, to, _had_boats, _rules.road_speed)
	# Scouts could find one later if there is none.
	if not way.is_empty():
		_known[[from, to]] = way.duplicate()
	return way


## [param minutes_per_region] is for land without a road.
func get_seconds(way: Array[Vector2i], minutes_per_region: float) -> float:
	var steps := 0.0
	for i in way.size() - 1:
		steps += 1.0 / _rules.road_speed if _map.is_road_between(way[i], way[i + 1]) else 1.0
	return steps * minutes_per_region * 60.0 / _scouting.get_speed()
