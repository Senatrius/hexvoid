class_name TerrainMap
extends RefCounted
## The natural land: mountains, water, soil quality and where forests grow. Knows nothing about
## farming or costs. The same hexes, seed and shares always give the same land.

enum Ground { ROCK, SOIL, SAND }
enum Soil { POOR, NORMAL, RICH, FROZEN }
## Keep the original values stable for saved climate IDs and landmark resources.
enum Climate { FREEZING = 3, COLD = 0, TEMPERATE = 1, HOT = 2, SCORCHING = 4 }
const CLIMATE_ORDER: Array[Climate] = [
	Climate.FREEZING, Climate.COLD, Climate.TEMPERATE, Climate.HOT, Climate.SCORCHING,
]

const NOISE_FREQUENCY := 0.1
## Cold mountains use finer noise, so they break the land into small pieces
## instead of a few large ranges.
const COLD_MOUNTAIN_FREQUENCY := 0.35
## How strongly forests prefer good soil. 0.0 ignores soil completely.
const FOREST_SOIL_PULL := 0.6
## Shares of each band's hexes, so every map has the same amount of each.
## "frozen" is a share of all non-mountain land. "rock" is the share of
## mountain-adjacent land that becomes rocky ground; "sand" is a share of the
## remaining non-rock land. Climate order runs from the top of the map down.
const BAND_SHARES: Dictionary[Climate, Dictionary] = {
	Climate.FREEZING: {
		"mountain": 0.12, "forest": 0.03, "poor": 0.0, "rich": 0.0,
		"frozen": 1.0, "rock": 1.0, "sand": 0.0,
	},
	Climate.COLD: {
		"mountain": 0.28, "forest": 0.2, "poor": 0.35, "rich": 0.08,
		"frozen": 0.5, "rock": 1.0, "sand": 0.0,
	},
	Climate.TEMPERATE: {
		"mountain": 0.08, "forest": 0.35, "poor": 0.25, "rich": 0.25,
		"frozen": 0.0, "rock": 0.35, "sand": 0.0,
	},
	Climate.HOT: {
		"mountain": 0.05, "forest": 0.1, "poor": 0.6, "rich": 0.05,
		"frozen": 0.0, "rock": 0.35, "sand": 0.3,
	},
	Climate.SCORCHING: {
		"mountain": 0.03, "forest": 0.03, "poor": 0.8, "rich": 0.0,
		"frozen": 0.0, "rock": 0.25, "sand": 0.65,
	},
}

## The bands of climate from the top of the map down, all equally wide.
var climates: Array[Climate] = CLIMATE_ORDER
## Set of hexes nothing can be built or grown on.
var mountains: Dictionary[Vector2i, bool] = {}
## Surface type of every terrain hex, including mountains.
var ground: Dictionary[Vector2i, Ground] = {}
## Soil quality of every hex that is neither mountain nor water. This remains separate from its surface.
var soil: Dictionary[Vector2i, Soil] = {}
## Set of hexes under rivers and lakes. They have a surface but no soil.
var water: Dictionary[Vector2i, bool] = {}
## Set of hexes that start out forested.
var forests: Dictionary[Vector2i, bool] = {}

# Found on first use. Pointy-top hexes in axial coordinates form rows by y.
var _top_row := 1 << 30
var _bottom_row := -(1 << 30)


## [param changes] replaces some of the [constant BAND_SHARES], by climate.
static func generate(all_hexes: Array[Vector2i], map_seed: int,
		bands_of_climate := CLIMATE_ORDER, changes: Dictionary[Climate, Dictionary] = {},
		has_water := true) -> TerrainMap:
	var map := TerrainMap.new()
	map.climates = bands_of_climate
	var height := _sample_noise(all_hexes, map_seed + 2)
	var fine_height := _sample_noise(all_hexes, map_seed + 3, COLD_MOUNTAIN_FREQUENCY)
	var fertility := _sample_noise(all_hexes, map_seed)
	var tree_cover := _sample_noise(all_hexes, map_seed + 1)
	for hex in all_hexes:
		tree_cover[hex] += fertility[hex] * FOREST_SOIL_PULL
	var bands := _split_into_bands(all_hexes, map.climates)
	var shares: Dictionary[Climate, Dictionary] = {}
	for climate in map.climates:
		shares[climate] = BAND_SHARES[climate].merged(changes.get(climate, {}), true)
	# Place every mountain before classifying adjacent ground, including across
	# temperature-band borders. This avoids order-dependent rocky edges.
	for climate in map.climates:
		var mountain_noise := fine_height if climate == Climate.COLD else height
		map._fill_mountains(bands[climate], shares[climate], mountain_noise)
	if has_water:
		map._add_water(all_hexes, height)
	for climate in map.climates:
		map._fill_band(bands[climate], shares[climate], fertility, tree_cover)
	return map


## Saves keep the land itself instead of its seed, so changing the generator
## never alters a map someone is already playing.
func to_save_data() -> Dictionary:
	return {"soil": Dictionary(soil), "ground": Dictionary(ground),
			"mountains": mountains.keys(), "water": water.keys(),
			"forests": forests.keys(), "climates": climates.map(
					func(climate: Climate) -> int: return climate)}


static func from_save_data(data: Dictionary) -> TerrainMap:
	var map := TerrainMap.new()
	for hex: Vector2i in data.soil:
		map.soil[hex] = data.soil[hex]
	for hex: Vector2i in data.mountains:
		map.mountains[hex] = true
	# Saves from before maps could differ have all five.
	if data.has("climates"):
		map.climates = []
		for climate: int in data.climates:
			map.climates.append(climate as Climate)
	# Saves from before there was water.
	for hex: Vector2i in data.get("water", []):
		map.water[hex] = true
	for hex: Vector2i in data.forests:
		map.forests[hex] = true
	# Older saves have no ground field; keep their existing land buildable and
	# infer only the obvious rock on mountains.
	var saved_ground: Dictionary = data.get("ground", {})
	for hex: Vector2i in saved_ground:
		map.ground[hex] = int(saved_ground[hex]) as Ground
	for hex: Vector2i in map.mountains:
		map.ground[hex] = Ground.ROCK
	for hex: Vector2i in map.soil:
		if not map.ground.has(hex):
			map.ground[hex] = Ground.SOIL
	return map


func has_hex(hex: Vector2i) -> bool:
	return soil.has(hex) or mountains.has(hex) or water.has(hex)


static func is_cold(climate: Climate) -> bool:
	return climate == Climate.FREEZING or climate == Climate.COLD


## The band is worked out from the bounds of the land.
func get_climate(hex: Vector2i) -> Climate:
	if _top_row > _bottom_row:
		for each: Vector2i in soil.keys() + mountains.keys() + water.keys():
			_top_row = mini(_top_row, each.y)
			_bottom_row = maxi(_bottom_row, each.y)
	var height := _bottom_row - _top_row + 1
	var band := floori(float(climates.size()) * float(hex.y - _top_row) / height)
	return climates[clampi(band, 0, climates.size() - 1)]


# Ranking instead of fixed thresholds gives every band repeatable proportions.
# Mountains are a separate pass so all mountain-adjacent ground can be classified.
func _fill_mountains(hexes: Array[Vector2i], shares: Dictionary,
		mountain_noise: Dictionary[Vector2i, float]) -> void:
	var by_height := _sorted_by_value(hexes, mountain_noise)
	var land_count := hexes.size() - roundi(hexes.size() * shares.mountain)
	for hex in by_height.slice(land_count):
		mountains[hex] = true
		ground[hex] = Ground.ROCK


func _add_water(hexes: Array[Vector2i], height: Dictionary[Vector2i, float]) -> void:
	var land := hexes.filter(func(hex: Vector2i) -> bool: return not mountains.has(hex))
	water = Rivers.find(land, mountains, height)
	for hex in water:
		ground[hex] = Ground.SOIL


func _fill_band(hexes: Array[Vector2i], shares: Dictionary,
		fertility: Dictionary[Vector2i, float], tree_cover: Dictionary[Vector2i, float]) -> void:
	var land := hexes.filter(func(hex: Vector2i) -> bool:
		return not mountains.has(hex) and not water.has(hex))
	for hex in land:
		ground[hex] = Ground.SOIL

	# Cold bands have a continuous rocky apron around mountains. In warmer bands,
	# only part of those neighbouring hexes turns to rock, leaving mixed edges.
	var beside_mountains := land.filter(func(hex: Vector2i) -> bool:
		return HexMath.neighbors(hex).any(func(near: Vector2i) -> bool:
			return mountains.has(near)))
	var rock_count := roundi(beside_mountains.size() * shares.rock)
	for hex in _sorted_by_value(beside_mountains, fertility).slice(0, rock_count):
		ground[hex] = Ground.ROCK

	# Sand is picked from the least fertile remaining land in the hot bands.
	var sandy_candidates := land.filter(func(hex: Vector2i) -> bool:
		return ground[hex] == Ground.SOIL)
	var sand_count := mini(sandy_candidates.size(), roundi(land.size() * shares.sand))
	for hex in _sorted_by_value(sandy_candidates, fertility).slice(0, sand_count):
		ground[hex] = Ground.SAND

	var by_fertility := _sorted_by_value(land, fertility)
	var frozen_count := clampi(roundi(land.size() * shares.frozen), 0, land.size())
	for hex in by_fertility.slice(0, frozen_count):
		soil[hex] = Soil.FROZEN
	var workable_land := by_fertility.slice(frozen_count)
	var poor_count := roundi(workable_land.size() * shares.poor)
	var rich_start := workable_land.size() - roundi(workable_land.size() * shares.rich)
	for i in workable_land.size():
		if i < poor_count:
			soil[workable_land[i]] = Soil.POOR
		elif i >= rich_start:
			soil[workable_land[i]] = Soil.RICH
		else:
			soil[workable_land[i]] = Soil.NORMAL

	var forest_candidates := land.filter(func(hex: Vector2i) -> bool:
		return ground[hex] != Ground.ROCK)
	var forest_count := mini(forest_candidates.size(), roundi(land.size() * shares.forest))
	var by_tree_cover := _sorted_by_value(forest_candidates, tree_cover)
	for hex in by_tree_cover.slice(forest_candidates.size() - forest_count):
		forests[hex] = true


# The same bands get_climate finds later from the finished land.
static func _split_into_bands(hexes: Array[Vector2i],
		of_climates: Array[Climate]) -> Dictionary[Climate, Array]:
	var finder := TerrainMap.new()
	finder.climates = of_climates
	for hex in hexes:
		finder.soil[hex] = Soil.NORMAL
	var bands: Dictionary[Climate, Array] = {}
	for climate in of_climates:
		bands[climate] = [] as Array[Vector2i]
	for hex in hexes:
		bands[finder.get_climate(hex)].append(hex)
	return bands


static func _sample_noise(hexes: Array[Vector2i], noise_seed: int,
		frequency := NOISE_FREQUENCY) -> Dictionary[Vector2i, float]:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = frequency
	var values: Dictionary[Vector2i, float] = {}
	for hex in hexes:
		values[hex] = noise.get_noise_2dv(HexMath.to_pixel(hex, 1.0))
	return values


static func _sorted_by_value(
		hexes: Array[Vector2i], values: Dictionary[Vector2i, float]) -> Array[Vector2i]:
	var sorted := hexes.duplicate()
	# The hex breaks ties, so equal noise values can't reorder the result.
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a < b if values[a] == values[b] else values[a] < values[b])
	return sorted
