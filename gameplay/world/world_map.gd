class_name WorldMap extends RefCounted
## The map of the world: one hex is a whole region. Home is in the middle, the
## coldest regions are at the top. Knows nothing about settlements.

const NOISE_FREQUENCY := 0.22
## How far the belts of climate wander up and down, as a share of the world.
const BELT_WOBBLE := 0.12
## Nobody starts on an island: this many neighbours of home are never sea.
const LAND_NEAR_HOME := 4
## The first way out is a choice between at least this many kinds of land.
const KINDS_NEAR_HOME := 2
## Worlds that would leave some kind of region out of reach are thrown away.
const MAX_TRIES := 50

var regions: Dictionary[Vector2i, WorldRegion] = {}


## The same seed always gives the same world.
static func generate(world_seed: int, catalog: Catalog) -> WorldMap:
	var map: WorldMap
	for i in MAX_TRIES:
		map = WorldMap.new()
		if catalog.regions.is_empty():
			return map
		map._fill(world_seed + i * 1000, catalog)
		if map._is_open(catalog):
			break
	return map


func get_region(hex: Vector2i) -> WorldRegion:
	return regions.get(hex)


## Regions on the way from one to the other, both ends included, or none. Only
## leads through scouted land, and over the sea with [param has_boats].
func get_way(from: Vector2i, to: Vector2i, has_boats: bool) -> Array[Vector2i]:
	return _find_way(from, to, func(region: WorldRegion) -> bool:
		return has_boats if region.kind.is_sea() else region.is_scouted)


func to_save_data() -> Dictionary:
	return {"regions": regions.values().map(func(region: WorldRegion) -> Dictionary:
		return region.to_save_data())}


static func from_save_data(data: Dictionary, catalog: Catalog) -> WorldMap:
	var map := WorldMap.new()
	for saved: Dictionary in data.regions:
		var region := WorldRegion.from_save_data(saved, catalog)
		if region != null:
			map.regions[region.hex] = region
	return map


# Goes outwards ring by ring, so the first way found is the shortest.
func _find_way(from: Vector2i, to: Vector2i, can_pass: Callable) -> Array[Vector2i]:
	var came_from: Dictionary[Vector2i, Vector2i] = {from: from}
	var open: Array[Vector2i] = [from]
	var i := 0
	while i < open.size() and not came_from.has(to):
		for near in HexMath.neighbors(open[i]):
			if regions.has(near) and not came_from.has(near) \
					and (near == to or can_pass.call(regions[near])):
				came_from[near] = open[i]
				open.append(near)
		i += 1
	var way: Array[Vector2i] = []
	if came_from.has(to):
		way = [to]
		while way[0] != from:
			way.push_front(came_from[way[0]])
	return way


# --- Making a world ---

func _fill(world_seed: int, catalog: Catalog) -> void:
	var rules := catalog.rules.world
	var random := RandomNumberGenerator.new()
	random.seed = world_seed
	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.frequency = NOISE_FREQUENCY
	var hexes := HexMath.hexes_in_range(World.HOME, rules.radius)
	var by_height := hexes.duplicate()
	by_height.erase(World.HOME)
	by_height.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var height_a := noise.get_noise_2dv(HexMath.to_pixel(a, 1.0))
		var height_b := noise.get_noise_2dv(HexMath.to_pixel(b, 1.0))
		return a < b if height_a == height_b else height_a < height_b)
	var kinds: Dictionary[Vector2i, RegionDef] = {}
	_place_kind(kinds, by_height, RegionDef.Place.SEA,
			roundi(hexes.size() * rules.sea_share), catalog)
	by_height.reverse()
	_place_kind(kinds, by_height, RegionDef.Place.HIGHLAND,
			roundi(hexes.size() * rules.highland_share), catalog)

	var names := {}
	for hex in hexes:
		if not kinds.has(hex):
			# A different part of the same noise, so belts don't follow the coast.
			var wobble := noise.get_noise_2dv(HexMath.to_pixel(hex, 1.0) + Vector2(500.0, 0.0))
			kinds[hex] = _get_belt(catalog, 0.5 + 0.5 * hex.y / float(rules.radius)
					+ (0.0 if hex == World.HOME else wobble * BELT_WOBBLE))
		regions[hex] = _make_region(hex, kinds[hex], names, random, catalog)
	regions[World.HOME].display_name = rules.home_name
	regions[World.HOME].is_scouted = true
	regions[World.HOME].speciality = null


# Takes the first [param count] of [param hexes].
static func _place_kind(kinds: Dictionary[Vector2i, RegionDef], hexes: Array[Vector2i],
		place: RegionDef.Place, count: int, catalog: Catalog) -> void:
	for kind: RegionDef in catalog.regions.values():
		if kind.place == place:
			for hex in hexes.slice(0, count):
				kinds[hex] = kind
			return


static func _get_belt(catalog: Catalog, latitude: float) -> RegionDef:
	var at := clampf(latitude, 0.0, 1.0)
	for kind: RegionDef in catalog.regions.values():
		if kind.place == RegionDef.Place.BELT \
				and at >= kind.latitude_from and at <= kind.latitude_to:
			return kind
	return catalog.regions.values()[0]


static func _make_region(hex: Vector2i, kind: RegionDef, names: Dictionary,
		random: RandomNumberGenerator, catalog: Catalog) -> WorldRegion:
	var region := WorldRegion.new()
	region.hex = hex
	region.kind = kind
	region.map_seed = random.randi()
	region.display_name = _pick_name(kind, names, random)
	if kind.is_sea():
		return region
	region.has_river = random.randf() < kind.river_chance
	if not kind.soil_weights.is_empty():
		region.soil = kind.soil_weights.keys()[random.rand_weighted(
				PackedFloat32Array(kind.soil_weights.values()))]
	var ores := kind.ores.duplicate()
	for i in mini(random.randi_range(kind.fewest_ores, kind.most_ores), ores.size()):
		region.ores.append(ores.pop_at(random.randi_range(0, ores.size() - 1)))
	var specialities := catalog.specialities.values().filter(
			func(speciality: SpecialityDef) -> bool:
				return speciality.regions.has(kind) \
						and (region.has_river or not speciality.needs_river))
	if not specialities.is_empty():
		region.speciality = specialities[random.randi_range(0, specialities.size() - 1)]
	return region


# No name twice, as long as there are enough.
static func _pick_name(kind: RegionDef, taken: Dictionary,
		random: RandomNumberGenerator) -> String:
	var free: Array[String] = []
	for start in kind.name_starts:
		for end in kind.name_ends:
			if not taken.has(start + end):
				free.append(start + end)
	if free.is_empty():
		return kind.display_name
	var picked := free[random.randi_range(0, free.size() - 1)]
	taken[picked] = true
	return picked


# Whether there is a choice from the start, and every kind can be reached on foot.
func _is_open(catalog: Catalog) -> bool:
	var near := HexMath.neighbors(World.HOME).filter(_is_land)
	var kinds: Dictionary[RegionDef, bool] = {}
	for hex: Vector2i in near:
		kinds[regions[hex].kind] = true
	if near.size() < LAND_NEAR_HOME or kinds.size() < KINDS_NEAR_HOME:
		return false
	return catalog.regions.values().all(func(kind: RegionDef) -> bool:
		return kind.is_sea() or regions.values().any(func(region: WorldRegion) -> bool:
			return region.kind == kind and not _find_way(World.HOME, region.hex,
					func(between: WorldRegion) -> bool: return not between.kind.is_sea()) \
					.is_empty()))


func _is_land(hex: Vector2i) -> bool:
	return regions.has(hex) and not regions[hex].kind.is_sea()
