class_name LandLayer extends MapLayer
## The land without anything on it: ground, water, mountains and where the known
## world ends.

func _watch() -> void:
	_connections.add(_map.sight_grew, forget)
	_connections.add(_map.land_changed, forget)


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
		add(_library.get_water(), at(hex), _style.ice if _map.is_ice(hex) else _style.water)
		return
	add(_library.get_ground(), at(hex),
			_style.ice if _map.is_ice(hex) else _style.get_ground_color(_map, hex))
	if _map.terrain.mountains.has(hex):
		_add_shade(hex)
		# Only a little, or a cave would end up behind its mountain.
		add(_library.get_mountain(vary(hex)), at(hex, (vary(hex) % 5 - 2) * 0.15))
