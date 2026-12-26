class_name PlaceLayer extends MapLayer
## What there is to find: ruins, caves and landmarks.

func _watch() -> void:
	_connections.add(_map.sight_grew, forget)
	_connections.add(_settlement.buildings.changed, forget)
	_connections.add(_settlement.exploration.explored, func(_hex: Vector2i) -> void: forget())


func _add_all() -> void:
	for hex in _map.ruins:
		if _map.revealed.has(hex):
			_add_shade(hex)
			add(_library.get_plain(PlaceModels.ruins), at(hex))
	for hex in _map.deposits:
		if _map.revealed.has(hex) and _settlement.buildings.get_at(hex) == null:
			add(_library.get_plain(PlaceModels.cave), at(hex))
			if _map.explored_caves.has(hex):
				add(_library.get_plain(PlaceModels.ore), at(hex), _map.deposits[hex].map_color)
	for hex in _map.landmarks:
		# One with something to mine already shows as a cave.
		if _map.revealed.has(hex) and not _map.deposits.has(hex):
			_add_shade(hex)
			add(_library.get_landmark(_map.landmarks[hex]), at(hex))
