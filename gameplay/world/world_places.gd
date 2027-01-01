class_name WorldPlaces extends RefCounted
## Decides where on the map of the world there is something to find. The same world
## and seed always give the same places.

## Regions between two places at least.
const SPACING := 3

var _map: WorldMap
var _random := RandomNumberGenerator.new()
var _taken: Array[Vector2i] = []


static func scatter(map: WorldMap, places_seed: int, catalog: Catalog) -> void:
	var places := WorldPlaces.new()
	places._map = map
	places._random.seed = places_seed
	var kinds := catalog.places.values().filter(
			func(kind: PlaceDef) -> bool: return not kind is DelveDef)
	# The pickiest first, or the others could take up the few spots they have.
	kinds.sort_custom(func(a: PlaceDef, b: PlaceDef) -> bool:
		return a.is_relic() and not b.is_relic())
	places._put_all(kinds)


## Puts all kinds of delves on the map that it doesn't have yet. They come after everything
## else, so older worlds can get new kinds. Nothing is taken away from there, so explorers
## leave them alone.
static func scatter_delves(map: WorldMap, places_seed: int, catalog: Catalog) -> void:
	var places := WorldPlaces.new()
	places._map = map
	places._random.seed = places_seed + 3
	var there: Array[PlaceDef] = []
	for region: WorldRegion in map.regions.values():
		if region.place != null or region.wonder != null:
			places._taken.append(region.hex)
			there.append(region.place)
	places._put_all(catalog.places.values().filter(func(kind: PlaceDef) -> bool:
		return kind is DelveDef and not there.has(kind)))
	for region: WorldRegion in map.regions.values():
		if region.get_delve() != null:
			region.place_left = 0.0


## Decides which places are guarded, and by whom. The further from home, the stronger
## they are. Nobody guards what has been visited already.
static func post_guards(map: WorldMap, guards_seed: int, catalog: Catalog) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = guards_seed + 1
	var rules := catalog.rules.explorers
	var way_home := map.get_land_distances(World.HOME)
	var nearest := 1 << 30
	for region: WorldRegion in map.regions.values():
		if region.place != null and region.place.is_one_near:
			nearest = mini(nearest, way_home.get(region.hex, nearest))
	for region: WorldRegion in map.regions.values():
		var is_guarded := region.place != null and random.randf() < region.place.guard_chance
		if not is_guarded or region.place_left < 1.0 \
				or (region.place.is_one_near and way_home.get(region.hex, -1) == nearest):
			continue
		var kinds := catalog.guards.values().filter(func(guard: GuardDef) -> bool:
			return not guard.only_below and guard.guards_relics == region.place.is_relic() \
					and (guard.regions.is_empty() or guard.regions.has(region.kind)))
		if kinds.is_empty():
			continue
		region.guard = kinds[random.randi_range(0, kinds.size() - 1)]
		region.guard_strength = roundf(rules.guard_strength * region.guard.strength
				* pow(rules.guard_growth, HexMath.distance(region.hex, World.HOME)))


func _put_all(kinds: Array) -> void:
	var near := kinds.filter(func(kind: PlaceDef) -> bool: return kind.is_one_near)
	# Those that may be closest first, or others could push them away from home.
	near.sort_custom(func(a: PlaceDef, b: PlaceDef) -> bool:
		return a.min_distance < b.min_distance)
	for kind: PlaceDef in near:
		_put_near(kind)
	for kind: PlaceDef in kinds:
		_put(kind, kind.count - (1 if kind.is_one_near else 0))


func _put(kind: PlaceDef, count: int) -> void:
	var spots := _get_spots(kind)
	while count > 0 and not spots.is_empty():
		var hex: Vector2i = spots.pop_at(_random.randi_range(0, spots.size() - 1))
		if _has_room(hex):
			_take(hex, kind)
			count -= 1


func _put_near(kind: PlaceDef) -> void:
	var way_home := _map.get_land_distances(World.HOME)
	var nearest := RegionMap.NOWHERE
	for hex in _get_spots(kind):
		if _has_room(hex) and way_home.has(hex) and (nearest == RegionMap.NOWHERE
				or way_home[hex] < way_home[nearest]):
			nearest = hex
	if nearest != RegionMap.NOWHERE:
		_take(nearest, kind)


func _take(hex: Vector2i, kind: PlaceDef) -> void:
	_map.regions[hex].place = kind
	_map.regions[hex].place_left = 1.0
	_taken.append(hex)


func _get_spots(kind: PlaceDef) -> Array[Vector2i]:
	return _map.regions.keys().filter(func(hex: Vector2i) -> bool:
		var region := _map.regions[hex]
		return not region.kind.is_sea() \
				and HexMath.distance(hex, World.HOME) >= kind.min_distance \
				and (kind.regions.is_empty() or kind.regions.has(region.kind)) \
				and (not kind.only_by_sea or _is_by_sea(hex)) \
				# Where people have settled already, there is nothing left to find.
				and region.display_name.is_empty())


func _has_room(hex: Vector2i) -> bool:
	return _taken.all(func(other: Vector2i) -> bool:
		return HexMath.distance(hex, other) >= SPACING)


func _is_by_sea(hex: Vector2i) -> bool:
	return HexMath.neighbors(hex).any(func(near: Vector2i) -> bool:
		return _map.regions.has(near) and _map.regions[near].kind.is_sea())
