class_name WonderGround extends RefCounted
## Finds the hexes of a region that a wonder lies on: not far from where settlers put
## up their camp, so nobody can miss it, but not in their way either.

## Hexes from the camp at least.
const MIN_DISTANCE := 8
## From the nearest place on, how much further away it can be.
const SPREAD := 3
## The two hexes in front of one, seen from the player. Piers point that way.
const IN_FRONT: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 1)]

var _map: RegionMap
var _center: Vector2i


func _init(map: RegionMap, center: Vector2i) -> void:
	_map = map
	_center = center


## Where its hex (0, 0) goes. Any free land will do if there is no place like it should
## be. [constant RegionMap.NOWHERE] if there isn't even that.
func find(wonder: WonderDef, place_seed: int) -> Vector2i:
	for ground: WonderDef.Ground in [wonder.ground, WonderDef.Ground.LAND]:
		var places := _get_nearest(wonder, ground)
		if not places.is_empty():
			var random := RandomNumberGenerator.new()
			random.seed = place_seed
			return places[random.randi_range(0, places.size() - 1)]
	return RegionMap.NOWHERE


func _get_nearest(wonder: WonderDef, ground: WonderDef.Ground) -> Array[Vector2i]:
	var by_distance: Dictionary[int, Array] = {}
	for hex: Vector2i in _map.terrain.ground:
		var distance := HexMath.distance(hex, _center)
		if distance >= MIN_DISTANCE and _fits(wonder.get_hexes(hex), ground):
			by_distance.get_or_add(distance, []).append(hex)
	var nearest: Array[Vector2i] = []
	if by_distance.is_empty():
		return nearest
	var first: int = by_distance.keys().min()
	for distance in range(first, first + SPREAD):
		nearest.append_array(by_distance.get(distance, []))
	return nearest


func _fits(hexes: Array[Vector2i], ground: WonderDef.Ground) -> bool:
	if hexes.any(func(hex: Vector2i) -> bool:
			return HexMath.distance(hex, _center) < MIN_DISTANCE or not _is_empty(hex)):
		return false
	if ground == WonderDef.Ground.MOUNTAIN:
		return hexes.all(func(hex: Vector2i) -> bool: return _map.terrain.mountains.has(hex))
	return hexes.all(func(hex: Vector2i) -> bool: return _map.terrain.soil.has(hex)) \
			and (ground != WonderDef.Ground.SHORE or hexes.any(_has_water_in_front))


func _has_water_in_front(hex: Vector2i) -> bool:
	return IN_FRONT.any(func(offset: Vector2i) -> bool: return _map.is_open_water(hex + offset))


func _is_empty(hex: Vector2i) -> bool:
	return _map.terrain.has_hex(hex) and not _map.deposits.has(hex) \
			and not _map.landmarks.has(hex) and not _map.ruins.has(hex) \
			and not _map.is_ice(hex) and not _map.is_protected_forest(hex)
