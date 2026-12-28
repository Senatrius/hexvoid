class_name LandLayer extends MapLayer
## The land without anything on it: ground, water, mountains and where the known
## world ends.

const MOUNTAIN_WIDTH := 1.2
const LOW_MOUNTAIN := 1.05
const HIGHEST_MOUNTAIN := 1.8
## How much taller a mountain is for each one next to it, so ranges have peaks.
const TALLER_PER_MOUNTAIN := 0.2
## The hexes a tall mountain would hide: its own and those right behind it.
const HIDDEN_BY_MOUNTAIN: Array[Vector2i] = [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, -1)]

func _watch() -> void:
	_connections.add(_map.sight_grew, forget)
	_connections.add(_map.land_changed, forget)
	_connections.add(_settlement.buildings.changed, forget)


func _add_all() -> void:
	var fog_hexes: Dictionary[Vector2i, bool] = {}
	var earth := _library.get_plain(LandModels.earth)
	for hex in _map.revealed:
		_add_land(hex)
		var is_edge := false
		for near in HexMath.neighbors(hex):
			if not _map.revealed.has(near):
				is_edge = true
				if _map.terrain.has_hex(near):
					fog_hexes[near] = true
		if is_edge:
			add(earth, at(hex).translated(Vector3(0, -0.2, 0) if _map.terrain.water.has(hex)
					else Vector3.ZERO))
	for hex in fog_hexes:
		add(_library.get_plain(LandModels.fog), at(hex), _style.fog)


func _add_land(hex: Vector2i) -> void:
	if _map.terrain.water.has(hex):
		if _map.is_ice(hex):
			add(_library.get_plain(LandModels.ice), at(hex), _style.ice)
		else:
			add(_library.get_water(), at(hex),
					Color(_style.water * _get_look(hex).water, get_shore_mask(hex, _is_shore)))
		return
	add(_library.get_ground(), at(hex),
			_style.ice if _map.is_ice(hex) else _style.get_ground_color(_map, hex))
	if _map.terrain.mountains.has(hex):
		_add_shade(hex)
		# Only a little, or a cave would end up behind its mountain.
		add(_library.get_mountain(vary(hex)), at(hex, (vary(hex) % 5 - 2) * 0.15,
				_get_mountain_size(hex)))


# Land that is still hidden has no shore yet, or it would show where the river ends.
func _is_shore(hex: Vector2i) -> bool:
	return _map.revealed.has(hex) and not _map.is_open_water(hex)


func _get_mountain_size(hex: Vector2i) -> Vector3:
	if HIDDEN_BY_MOUNTAIN.any(func(offset: Vector2i) -> bool: return _has_something(hex + offset)):
		return Vector3(MOUNTAIN_WIDTH, LOW_MOUNTAIN, MOUNTAIN_WIDTH)
	var mountains := HexMath.neighbors(hex).filter(func(near: Vector2i) -> bool:
		return _map.terrain.mountains.has(near)).size()
	return Vector3(MOUNTAIN_WIDTH, minf(LOW_MOUNTAIN + TALLER_PER_MOUNTAIN * mountains,
			HIGHEST_MOUNTAIN), MOUNTAIN_WIDTH)


# Something the player knows about and should be able to see. A low mountain must not
# give away what is still hidden.
func _has_something(hex: Vector2i) -> bool:
	return _map.revealed.has(hex) and (_settlement.buildings.get_at(hex) != null
			or _map.deposits.has(hex) or _map.landmarks.has(hex) or _map.ruins.has(hex)
			or _map.project_hexes.has(hex))
