class_name WorldWonders extends RefCounted
## Decides which region of the world each wonder lies in. The same world and seed
## always give the same regions. Every wonder there is lies somewhere, and one of them
## is close to home, as a first taste.

## Regions between two wonders at least, unless there is no room for that.
const SPACING := 4
## Regions from home at least. New settlements can't be much closer.
const MIN_DISTANCE := 5
## Steps over land from home that still count as close.
const NEAR := 9

var _map: WorldMap
var _random := RandomNumberGenerator.new()
var _taken: Array[Vector2i] = []


static func scatter(map: WorldMap, wonders_seed: int, catalog: Catalog) -> void:
	var wonders := WorldWonders.new()
	wonders._map = map
	for region: WorldRegion in map.regions.values():
		region.wonder = null
	# Not the numbers that places are scattered with.
	wonders._random.seed = wonders_seed + 2
	var spots: Dictionary[WonderDef, Array] = {}
	for wonder: WonderDef in catalog.wonders.values():
		spots[wonder] = wonders._get_spots(wonder)
	var left := spots.keys()
	left.erase(wonders._put_near(spots))
	# The pickiest first, or the others could take up the few spots they have.
	left.sort_custom(func(a: WonderDef, b: WonderDef) -> bool:
		return spots[a].size() < spots[b].size())
	for wonder: WonderDef in left:
		wonders._put(wonder, spots[wonder])


# Returns which one it was, or null if nothing fits near home.
func _put_near(spots: Dictionary[WonderDef, Array]) -> WonderDef:
	var way_home := _map.get_land_distances(World.HOME)
	var choices: Array[Array] = []
	for wonder in spots:
		for hex: Vector2i in spots[wonder]:
			if way_home.get(hex, NEAR + 1) <= NEAR:
				choices.append([wonder, hex])
	if choices.is_empty():
		return null
	var choice := choices[_random.randi_range(0, choices.size() - 1)]
	_take(choice[1], choice[0])
	return choice[0]


func _put(wonder: WonderDef, spots: Array) -> void:
	for spacing in range(SPACING, 0, -1):
		var free := spots.filter(func(hex: Vector2i) -> bool:
			return _taken.all(func(other: Vector2i) -> bool:
				return HexMath.distance(hex, other) >= spacing))
		if not free.is_empty():
			_take(free[_random.randi_range(0, free.size() - 1)], wonder)
			return


func _take(hex: Vector2i, wonder: WonderDef) -> void:
	_map.regions[hex].wonder = wonder
	_taken.append(hex)


func _get_spots(wonder: WonderDef) -> Array[Vector2i]:
	return _map.regions.keys().filter(func(hex: Vector2i) -> bool:
		var region := _map.regions[hex]
		return not region.kind.is_sea() \
				and HexMath.distance(hex, World.HOME) >= MIN_DISTANCE \
				and (wonder.regions.is_empty() or wonder.regions.has(region.kind)) \
				and (not wonder.only_by_sea or _map.is_by_sea(hex)) \
				and (not wonder.only_with_river or region.has_river) \
				# One thing to find is enough, and people who live there would know.
				and region.place == null and region.display_name.is_empty())
