class_name TerrainMap
extends RefCounted
## The natural land: mountains, soil quality and where forests grow. Knows nothing about
## farming or costs. The same hexes, seed and shares always give the same land.

enum Soil { POOR, NORMAL, RICH }
enum Climate { COLD, TEMPERATE, HOT }

const NOISE_FREQUENCY := 0.1
## Cold mountains use finer noise, so they break the land into small pieces
## instead of a few large ranges.
const COLD_MOUNTAIN_FREQUENCY := 0.35
## How strongly forests prefer good soil. 0.0 ignores soil completely.
const FOREST_SOIL_PULL := 0.6
## Shares of each band's hexes, so every map has the same amount of each. For
## gameplay, not realism: temperate land is a mix, hot land has few trees and
## little fertile soil, cold land is full of mountains.
const BAND_SHARES: Dictionary[Climate, Dictionary] = {
	Climate.COLD: {"mountain": 0.22, "forest": 0.35, "poor": 0.3, "rich": 0.15},
	Climate.TEMPERATE: {"mountain": 0.08, "forest": 0.35, "poor": 0.25, "rich": 0.25},
	Climate.HOT: {"mountain": 0.05, "forest": 0.1, "poor": 0.6, "rich": 0.05},
}

## Set of hexes nothing can be built or grown on.
var mountains: Dictionary[Vector2i, bool] = {}
## Soil of every hex that is not a mountain.
var soil: Dictionary[Vector2i, Soil] = {}
## Set of hexes that start out forested.
var forests: Dictionary[Vector2i, bool] = {}

# Found on first use. Pointy-top hexes in axial coordinates form rows by y.
var _top_row := 1 << 30
var _bottom_row := -(1 << 30)


static func generate(all_hexes: Array[Vector2i], map_seed: int) -> TerrainMap:
	var map := TerrainMap.new()
	var height := _sample_noise(all_hexes, map_seed + 2)
	var fine_height := _sample_noise(all_hexes, map_seed + 3, COLD_MOUNTAIN_FREQUENCY)
	var fertility := _sample_noise(all_hexes, map_seed)
	var tree_cover := _sample_noise(all_hexes, map_seed + 1)
	for hex in all_hexes:
		tree_cover[hex] += fertility[hex] * FOREST_SOIL_PULL
	var bands := _split_into_bands(all_hexes)
	for climate in bands:
		var mountain_noise := fine_height if climate == Climate.COLD else height
		map._fill_band(bands[climate], BAND_SHARES[climate],
				mountain_noise, fertility, tree_cover)
	return map


## Saves keep the land itself instead of its seed, so changing the generator
## never alters a map someone is already playing.
func to_save_data() -> Dictionary:
	return {"soil": Dictionary(soil), "mountains": mountains.keys(), "forests": forests.keys()}


static func from_save_data(data: Dictionary) -> TerrainMap:
	var map := TerrainMap.new()
	for hex: Vector2i in data.soil:
		map.soil[hex] = data.soil[hex]
	for hex: Vector2i in data.mountains:
		map.mountains[hex] = true
	for hex: Vector2i in data.forests:
		map.forests[hex] = true
	return map


func has_hex(hex: Vector2i) -> bool:
	return soil.has(hex) or mountains.has(hex)


## For testing only: three equal bands from the top of the map down. Taken from the
## land itself, so saves need nothing new. Needs a real climate model later.
func get_climate(hex: Vector2i) -> Climate:
	if _top_row > _bottom_row:
		for each: Vector2i in soil.keys() + mountains.keys():
			_top_row = mini(_top_row, each.y)
			_bottom_row = maxi(_bottom_row, each.y)
	var height := _bottom_row - _top_row + 1
	var band := floori(3.0 * (hex.y - _top_row) / height)
	return clampi(band, 0, 2) as Climate


# Ranking hexes instead of using fixed noise thresholds guarantees every map the
# same amount of rich soil, forest and mountain in each band, whatever the seed.
func _fill_band(hexes: Array[Vector2i], shares: Dictionary,
		mountain_noise: Dictionary[Vector2i, float], fertility: Dictionary[Vector2i, float],
		tree_cover: Dictionary[Vector2i, float]) -> void:
	var by_height := _sorted_by_value(hexes, mountain_noise)
	var land_count := hexes.size() - roundi(hexes.size() * shares.mountain)
	for hex in by_height.slice(land_count):
		mountains[hex] = true
	var land := by_height.slice(0, land_count)

	var by_fertility := _sorted_by_value(land, fertility)
	var poor_count := roundi(land.size() * shares.poor)
	var rich_start := land.size() - roundi(land.size() * shares.rich)
	for i in by_fertility.size():
		if i < poor_count:
			soil[by_fertility[i]] = Soil.POOR
		elif i >= rich_start:
			soil[by_fertility[i]] = Soil.RICH
		else:
			soil[by_fertility[i]] = Soil.NORMAL

	var by_tree_cover := _sorted_by_value(land, tree_cover)
	for hex in by_tree_cover.slice(land.size() - roundi(land.size() * shares.forest)):
		forests[hex] = true


# The same bands get_climate finds later from the finished land.
static func _split_into_bands(hexes: Array[Vector2i]) -> Dictionary[Climate, Array]:
	var finder := TerrainMap.new()
	for hex in hexes:
		finder.soil[hex] = Soil.NORMAL
	var bands: Dictionary[Climate, Array] = {}
	for climate: Climate in Climate.values():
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
