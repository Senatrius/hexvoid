class_name RoadLayer extends MapLayer
## Paving under the town, roads and bridges. Through fields, trees and stones a road
## is only dotted, so they stay whole. Ways nobody has worn yet aren't
## drawn: they are just people walking across the land.

func _watch() -> void:
	_connections.add(_map.sight_grew, forget)
	_connections.add(_settlement.buildings.changed, forget)
	_connections.add(_settlement.land.changed, forget)
	_connections.add(_settlement.roads.changed, forget)
	_connections.add(_settlement.modifiers.changed, forget)


func _add_all() -> void:
	for hex in _map.revealed:
		if _settlement.buildings.is_town(hex):
			add(_library.get_plain(LandModels.paving), at(hex), _style.paving)
	var bridges: Dictionary[Vector2i, Array] = {}
	for step in _settlement.roads.steps:
		var ends := Traffic.get_step_ends(step)
		_add_road(ends[0], ends[1], bridges)
		_add_road(ends[1], ends[0], bridges)
	for hex in bridges:
		_add_bridge(hex, bridges[hex])


# From the middle of [param hex] to its edge. What lies on water is only added to
# [param bridges], because its shape depends on every way that meets there.
func _add_road(hex: Vector2i, towards: Vector2i, bridges: Dictionary[Vector2i, Array]) -> void:
	if not _map.revealed.has(hex) or _settlement.buildings.is_town(hex) or _map.is_ice(hex) \
			or _map.terrain.mountains.has(hex):
		return
	if _map.is_open_water(hex):
		if _settlement.ways.has_bridges():
			bridges.get_or_add(hex, []).append(towards)
	elif _settlement.land.is_covered(hex):
		add(_library.get_plain(LandModels.trail), at(hex, _get_turn(hex, towards)), _style.trail)
	else:
		add(_library.get_plain(LandModels.road), at(hex, _get_turn(hex, towards)), _style.road)


# Straight across, or a landing in the middle with a bridge to every side that is
# used and a railing on the others.
func _add_bridge(hex: Vector2i, sides: Array) -> void:
	if sides.size() == 2 and sides[0] + sides[1] == hex * 2:
		for side: Vector2i in sides:
			add(_library.get_plain(LandModels.bridge), at(hex, _get_turn(hex, side)))
		return
	add(_library.get_plain(LandModels.landing), at(hex))
	for near in HexMath.neighbors(hex):
		add(_library.get_plain(LandModels.bridge_from_landing if sides.has(near)
				else LandModels.landing_railing), at(hex, _get_turn(hex, near)))


static func _get_turn(from: Vector2i, to: Vector2i) -> float:
	var way := get_center(to) - get_center(from)
	return atan2(way.x, way.z)
