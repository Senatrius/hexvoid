class_name RoadLayer extends MapLayer
## Paving under the town, roads and bridges. Ways nobody has worn yet aren't
## drawn: they are just people walking across the land.

func _watch() -> void:
	_connections.add(_map.sight_grew, forget)
	_connections.add(_settlement.buildings.changed, forget)
	_connections.add(_settlement.roads.changed, forget)
	_connections.add(_settlement.modifiers.changed, forget)


func _add_all() -> void:
	for hex in _map.revealed:
		if _settlement.buildings.is_town(hex):
			add(_library.get_plain(LandModels.paving), at(hex), _style.paving)
	for hex in _settlement.roads.roads:
		if _map.revealed.has(hex) and not _settlement.buildings.is_town(hex) \
				and not _map.is_ice(hex):
			_add_road(hex)


# From the middle of the hex towards every road and building it leads to.
func _add_road(hex: Vector2i) -> void:
	var is_water := _map.is_open_water(hex)
	if is_water and not _settlement.ways.has_bridges():
		return
	var model := _library.get_plain(LandModels.bridge if is_water else LandModels.road)
	var color := Color.WHITE if is_water else _style.road
	for near in HexMath.neighbors(hex):
		var is_end := _settlement.ways.is_road_end(near)
		if not is_end and (not _settlement.roads.roads.has(near) or _map.is_ice(near)):
			continue
		var way := get_center(near) - get_center(hex)
		var turn := atan2(way.x, way.z)
		add(model, at(hex, turn), color)
		if is_end and not _settlement.buildings.is_town(near) \
				and not _map.terrain.mountains.has(near):
			add(_library.get_plain(LandModels.road), at(near, turn + PI), _style.road)
