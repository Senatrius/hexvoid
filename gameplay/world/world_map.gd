class_name WorldMap extends RefCounted
## The map of the world: one hex is a region big enough for a settlement. Home is in
## the middle, the coldest regions are at the top. Knows nothing about settlements.

## Bumps from home to the edge of the world. More make smaller seas and more of them.
const NOISE_SCALE := 1.1
## A different part of the same noise, so mountains and belts don't follow the coast.
const FAR_OFF := Vector2(500.0, 0.0)
## How far the belts of climate wander up and down, as a share of the world.
const BELT_WOBBLE := 0.12
## Nobody starts on an island: this many neighbours of home are never sea.
const LAND_NEAR_HOME := 4
## The first way out is a choice between at least this many kinds of land, not much
## further away than the first new settlement has to be.
const KINDS_NEAR_HOME := 2
const NEAR := 4
## At least this share of all land can be reached from home without boats.
const HOMELAND_SHARE := 0.25
## Worlds that don't keep to all this are thrown away.
const MAX_TRIES := 50

var regions: Dictionary[Vector2i, WorldRegion] = {}
## Regions with a finished piece of the World road, and the settlements it joins.
var paved: Dictionary[Vector2i, bool] = {}
## Whether rivers and the sea are as good as a road.
var are_waters_open := false
## Regions that megaprojects stand on. Nothing else can be there.
var built_over: Dictionary[Vector2i, bool] = {}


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
	map.see_around(World.HOME, catalog.rules.world.first_sight)
	WorldPlaces.scatter(map, world_seed, catalog)
	WorldPlaces.post_guards(map, world_seed, catalog)
	WorldWonders.scatter(map, world_seed, catalog)
	WorldPlaces.scatter_delves(map, world_seed, catalog)
	return map


func get_region(hex: Vector2i) -> WorldRegion:
	return regions.get(hex)


func is_by_sea(hex: Vector2i) -> bool:
	return HexMath.neighbors(hex).any(func(near: Vector2i) -> bool:
		return regions.has(near) and regions[near].kind.is_sea())


## Regions on the way from one to the other, both ends included, or none. Leads
## through scouted land, or through all that can be seen if [param is_scouting], and
## over the sea with [param has_boats].
func get_way(from: Vector2i, to: Vector2i, has_boats: bool,
		is_scouting := false) -> Array[Vector2i]:
	var came_from := _search(from, _can_pass.bind(has_boats, is_scouting), to)
	var way: Array[Vector2i] = []
	if came_from.has(to) and regions[to].is_seen:
		way = [to]
		while way[0] != from:
			way.push_front(came_from[way[0]])
	return way


## How many steps it is to every region that can be reached. Much faster than asking
## for the way to each.
func get_distances(from: Vector2i, has_boats: bool,
		is_scouting := false) -> Dictionary[Vector2i, int]:
	return _count_steps(from, _search(from, _can_pass.bind(has_boats, is_scouting)))


static func _count_steps(from: Vector2i,
		came_from: Dictionary[Vector2i, Vector2i]) -> Dictionary[Vector2i, int]:
	var distances: Dictionary[Vector2i, int] = {from: 0}
	# In the order they were reached, so the one before is always known.
	for hex in came_from:
		if hex != from:
			distances[hex] = distances[came_from[hex]] + 1
	return distances


## How many rations it takes from [param from] to everywhere in sight that can be
## reached. Entering a region costs, leaving the first one doesn't.
func get_travel_costs(from: Vector2i, has_boats: bool) -> Dictionary[Vector2i, int]:
	var costs: Dictionary[Vector2i, int] = {}
	# Regions to look at next, by what it costs to get there. Costs are small whole
	# numbers, so going through the lists in order always finds the cheapest first.
	var open: Array[Array] = [[from]]
	var cost := 0
	while cost < open.size():
		for hex: Vector2i in open[cost]:
			if costs.has(hex):
				continue
			costs[hex] = cost
			for near in HexMath.neighbors(hex):
				if costs.has(near) or not regions.has(near) \
						or not _can_pass(regions[near], has_boats, true):
					continue
				var next := cost + regions[near].kind.travel_cost
				while open.size() <= next:
					open.append([])
				open[next].append(near)
		cost += 1
	return costs


## The way that takes the fewest rations, both ends included, or none.
func get_cheapest_way(from: Vector2i, to: Vector2i, has_boats: bool) -> Array[Vector2i]:
	var costs := get_travel_costs(from, has_boats)
	var way: Array[Vector2i] = []
	if not costs.has(to):
		return way
	way = [to]
	# Back from the end, always to where the last step came from.
	while way[0] != from:
		var before: int = costs[way[0]] - regions[way[0]].kind.travel_cost
		for near in HexMath.neighbors(way[0]):
			if costs.get(near, -1) == before:
				way.push_front(near)
				break
	return way


# --- Roads ---

## Whether there is a road, or water that is as good as one.
func has_road(hex: Vector2i) -> bool:
	if paved.has(hex):
		return true
	if not are_waters_open or not regions.has(hex):
		return false
	var region := regions[hex]
	return region.is_seen if region.kind.is_sea() else region.is_scouted and region.has_river


func is_road_between(a: Vector2i, b: Vector2i) -> bool:
	return has_road(a) and has_road(b)


## Shows everything there is, everywhere.
func scout_all() -> void:
	for region: WorldRegion in regions.values():
		region.is_seen = true
		region.is_scouted = true


## All regions that a road joins with this one, itself included.
func get_joined(from: Vector2i) -> Dictionary[Vector2i, bool]:
	var joined: Dictionary[Vector2i, bool] = {from: true}
	var open: Array[Vector2i] = [from]
	while has_road(from) and not open.is_empty():
		for near in HexMath.neighbors(open.pop_back()):
			if has_road(near) and not joined.has(near):
				joined[near] = true
				open.append(near)
	return joined


## How many times the usual price a road costs there.
func get_road_price(hex: Vector2i, sea_factor: int) -> int:
	return sea_factor if regions[hex].kind.is_sea() else regions[hex].kind.travel_cost


## The fastest way for wagons, both ends included, or none. On a road they are
## [param road_speed] times as fast.
func get_wagon_way(from: Vector2i, to: Vector2i, has_boats: bool,
		road_speed: int) -> Array[Vector2i]:
	return _find_way(from, to, has_boats, func(a: Vector2i, b: Vector2i) -> int:
		return 1 if is_road_between(a, b) else road_speed)


## The cheapest way to build a road along, both ends included, or none. Goes along
## the road there is where that saves anything.
func get_road_way(from: Vector2i, to: Vector2i, has_boats: bool,
		sea_factor: int) -> Array[Vector2i]:
	return _find_way(from, to, has_boats, func(_a: Vector2i, b: Vector2i) -> int:
		return 1 if has_road(b) else 10 * get_road_price(b, sea_factor))


# Regions are looked at in the order of what it costs to get there. Costs are small
# whole numbers, so a list for each of them is enough.
func _find_way(from: Vector2i, to: Vector2i, has_boats: bool,
		get_cost: Callable) -> Array[Vector2i]:
	var came_from: Dictionary[Vector2i, Vector2i] = {}
	# Pairs of a region and the one before it.
	var open: Array[Array] = [[[from, from]]]
	var cost := 0
	while cost < open.size() and not came_from.has(to):
		for step: Array in open[cost]:
			var hex: Vector2i = step[0]
			if came_from.has(hex):
				continue
			came_from[hex] = step[1]
			if hex != from and not _can_pass(regions[hex], has_boats, false):
				continue
			for near in HexMath.neighbors(hex):
				if came_from.has(near) or not regions.has(near):
					continue
				var next: int = cost + get_cost.call(hex, near)
				while open.size() <= next:
					open.append([])
				open[next].append([near, hex])
		cost += 1
	var way: Array[Vector2i] = []
	if came_from.has(to) and regions[to].is_seen:
		way = [to]
		while way[0] != from:
			way.push_front(came_from[way[0]])
	return way


## Steps to all land that can be reached on foot, whether anyone has seen it or not.
func get_land_distances(from: Vector2i) -> Dictionary[Vector2i, int]:
	return _count_steps(from, _search(from, func(region: WorldRegion) -> bool:
		return not region.kind.is_sea()))


## Shows what kinds of regions there are around a hex.
func see_around(center: Vector2i, distance: int) -> void:
	for hex in HexMath.hexes_in_range(center, distance):
		if regions.has(hex):
			regions[hex].is_seen = true


## Scouts everything around a hex and shows what lies beyond. Returns how much land
## that is that wasn't scouted before.
func scout_around(center: Vector2i, distance: int, sight: int) -> int:
	var count := 0
	for hex in HexMath.hexes_in_range(center, distance):
		if regions.has(hex) and not regions[hex].is_scouted:
			regions[hex].is_scouted = true
			count += 0 if regions[hex].kind.is_sea() else 1
	see_around(center, distance + sight)
	return count


## Gives a region a name of its own, if it has none.
func name_region(hex: Vector2i) -> void:
	var region := regions[hex]
	if region.display_name.is_empty():
		region.display_name = _pick_name(region)


func to_save_data() -> Dictionary:
	return {"regions": regions.values().map(func(region: WorldRegion) -> Dictionary:
		return region.to_save_data())}


static func from_save_data(data: Dictionary, catalog: Catalog) -> WorldMap:
	var map := WorldMap.new()
	for saved: Dictionary in data.regions:
		var region := WorldRegion.from_save_data(saved, catalog)
		if region != null:
			map.regions[region.hex] = region
	map._grow(catalog)
	# Worlds from before there was anything to find, or anyone to guard it.
	if map.regions.has(World.HOME):
		var places_seed := map.regions[World.HOME].map_seed
		if not data.regions[0].has("place"):
			WorldPlaces.scatter(map, places_seed, catalog)
		if not data.regions[0].has("guard"):
			WorldPlaces.post_guards(map, places_seed, catalog)
		if not data.regions[0].has("wonder"):
			WorldWonders.scatter(map, places_seed, catalog)
		if not map.regions.values().any(func(region: WorldRegion) -> bool:
				return region.get_delve() != null):
			WorldPlaces.scatter_delves(map, places_seed, catalog)
	return map


# Worlds used to be much smaller. The old one stays in the middle of a new one.
func _grow(catalog: Catalog) -> void:
	var radius := catalog.rules.world.radius
	if not regions.has(World.HOME) or regions.has(Vector2i(radius, 0)):
		return
	var bigger := generate(regions[World.HOME].map_seed, catalog)
	for hex in bigger.regions:
		if not regions.has(hex):
			regions[hex] = bigger.regions[hex]
	for hex: Vector2i in regions.keys():
		if regions[hex].is_scouted:
			see_around(hex, catalog.rules.world.sight)


# Goes outwards ring by ring, so the first way found is the shortest. Returns where
# each region was reached from. Ends early once [param to] is found.
func _search(from: Vector2i, can_pass: Callable,
		to := RegionMap.NOWHERE) -> Dictionary[Vector2i, Vector2i]:
	var came_from: Dictionary[Vector2i, Vector2i] = {from: from}
	var open: Array[Vector2i] = [from]
	var i := 0
	while i < open.size() and not came_from.has(to):
		# The last step can lead anywhere, the ones before can't.
		if i == 0 or can_pass.call(regions[open[i]]):
			for near in HexMath.neighbors(open[i]):
				if regions.has(near) and not came_from.has(near):
					came_from[near] = open[i]
					open.append(near)
		i += 1
	return came_from


static func _can_pass(region: WorldRegion, has_boats: bool, is_scouting: bool) -> bool:
	if region.kind.is_sea():
		return has_boats and region.is_seen
	return region.is_seen if is_scouting else region.is_scouted


# --- Making a world ---

func _fill(world_seed: int, catalog: Catalog) -> void:
	var rules := catalog.rules.world
	var random := RandomNumberGenerator.new()
	random.seed = world_seed
	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.frequency = NOISE_SCALE / rules.radius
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
	# Mountains form ranges, along where another noise changes its sign.
	var ridges: Dictionary[Vector2i, float] = {}
	for hex in by_height:
		if not kinds.has(hex):
			ridges[hex] = absf(noise.get_noise_2dv(HexMath.to_pixel(hex, 1.0) - FAR_OFF))
	var by_ridge := ridges.keys()
	by_ridge.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a < b if ridges[a] == ridges[b] else ridges[a] < ridges[b])
	_place_kind(kinds, by_ridge, RegionDef.Place.HIGHLAND,
			roundi(hexes.size() * rules.highland_share), catalog)

	for hex in hexes:
		if not kinds.has(hex):
			var wobble := noise.get_noise_2dv(HexMath.to_pixel(hex, 1.0) + FAR_OFF)
			kinds[hex] = _get_belt(catalog, 0.5 + 0.5 * hex.y / float(rules.radius)
					+ (0.0 if hex == World.HOME else wobble * BELT_WOBBLE))
		regions[hex] = _make_region(hex, kinds[hex], random, catalog)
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


static func _make_region(hex: Vector2i, kind: RegionDef,
		random: RandomNumberGenerator, catalog: Catalog) -> WorldRegion:
	var region := WorldRegion.new()
	region.hex = hex
	region.kind = kind
	region.map_seed = random.randi()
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
func _pick_name(region: WorldRegion) -> String:
	var taken := regions.values().map(
			func(other: WorldRegion) -> String: return other.display_name)
	var free: Array[String] = []
	for start in region.kind.name_starts:
		for end in region.kind.name_ends:
			if not taken.has(start + end):
				free.append(start + end)
	return region.kind.display_name if free.is_empty() \
			else free[region.map_seed % free.size()]


func _is_open(catalog: Catalog) -> bool:
	if HexMath.neighbors(World.HOME).filter(_is_land).size() < LAND_NEAR_HOME:
		return false
	var homeland := _search(World.HOME, func(region: WorldRegion) -> bool:
		return not region.kind.is_sea()).keys().filter(_is_land)
	var near: Dictionary[RegionDef, bool] = {}
	var all: Dictionary[RegionDef, bool] = {}
	for hex: Vector2i in homeland:
		if HexMath.distance(hex, World.HOME) <= catalog.rules.world.settlement_distance + NEAR:
			near[regions[hex].kind] = true
	for region: WorldRegion in regions.values():
		all[region.kind] = true
	return near.size() >= KINDS_NEAR_HOME \
			and homeland.size() >= HOMELAND_SHARE * regions.keys().filter(_is_land).size() \
			and catalog.regions.values().all(func(kind: RegionDef) -> bool:
				return kind.is_sea() or all.has(kind))


func _is_land(hex: Vector2i) -> bool:
	return regions.has(hex) and not regions[hex].kind.is_sea()
