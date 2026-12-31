class_name MountainLayer extends MapLayer
## Mountains, taller within a range so it has peaks, but low in front of anything
## worth seeing. Apart from [LandLayer], because buildings matter here and drawing all
## the land again for every one of them would take long. Wonders bring their own peaks.

const WIDTH := 1.2
const LOWEST := 1.05
const HIGHEST := 1.8
## How much taller a mountain is for each one next to it.
const TALLER_PER_NEIGHBOR := 0.2
## The hexes a tall mountain would hide: its own and those right behind it.
const HIDDEN: Array[Vector2i] = [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, -1)]


func _watch() -> void:
	_connections.add(_map.sight_grew, forget)
	_connections.add(_map.land_changed, forget)
	_connections.add(_settlement.buildings.changed, forget)


func _add_all() -> void:
	for hex in _map.terrain.mountains:
		if _map.revealed.has(hex) and not _map.project_hexes.has(hex):
			_add_shade(hex)
			# Only a little, or a cave would end up behind its mountain.
			add(_library.get_mountain(vary(hex)), at(hex, (vary(hex) % 5 - 2) * 0.15,
					_get_size(hex)))


func _get_size(hex: Vector2i) -> Vector3:
	if HIDDEN.any(func(offset: Vector2i) -> bool: return _has_something(hex + offset)):
		return Vector3(WIDTH, LOWEST, WIDTH)
	var near_count := HexMath.neighbors(hex).filter(func(near: Vector2i) -> bool:
		return _map.terrain.mountains.has(near)).size()
	return Vector3(WIDTH, minf(LOWEST + TALLER_PER_NEIGHBOR * near_count, HIGHEST), WIDTH)


# Something the player knows about and should be able to see. A low mountain must not
# give away what is still hidden.
func _has_something(hex: Vector2i) -> bool:
	return _map.revealed.has(hex) and (_settlement.buildings.get_at(hex) != null
			or _map.deposits.has(hex) or _map.landmarks.has(hex) or _map.ruins.has(hex)
			or _map.project_hexes.has(hex))
