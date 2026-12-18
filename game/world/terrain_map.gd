class_name TerrainMap
extends RefCounted
## The natural land: mountains, soil quality and where forests grow. Knows nothing about
## farming or costs. The same hexes, seed and shares always give the same land.

enum Soil { POOR, NORMAL, RICH }
enum Climate { COLD, TEMPERATE, HOT }

const NOISE_FREQUENCY := 0.1
const POOR_SHARE := 0.3
const RICH_SHARE := 0.2
const FOREST_SHARE := 0.3
const MOUNTAIN_SHARE := 0.12
## How strongly forests prefer good soil. 0.0 ignores soil completely.
const FOREST_SOIL_PULL := 0.6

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
	var by_height := _sorted_by_value(all_hexes, _sample_noise(all_hexes, map_seed + 2))
	var land_count := all_hexes.size() - roundi(all_hexes.size() * MOUNTAIN_SHARE)
	for hex in by_height.slice(land_count):
		map.mountains[hex] = true
	var hexes := by_height.slice(0, land_count)

	var fertility := _sample_noise(hexes, map_seed)
	var tree_cover := _sample_noise(hexes, map_seed + 1)
	for hex in hexes:
		tree_cover[hex] += fertility[hex] * FOREST_SOIL_PULL

	# Ranking hexes instead of using fixed noise thresholds guarantees every
	# map the same amount of rich soil and forest, whatever the seed.
	var by_fertility := _sorted_by_value(hexes, fertility)
	var poor_count := roundi(hexes.size() * POOR_SHARE)
	var rich_start := hexes.size() - roundi(hexes.size() * RICH_SHARE)
	for i in by_fertility.size():
		if i < poor_count:
			map.soil[by_fertility[i]] = Soil.POOR
		elif i >= rich_start:
			map.soil[by_fertility[i]] = Soil.RICH
		else:
			map.soil[by_fertility[i]] = Soil.NORMAL

	var by_tree_cover := _sorted_by_value(hexes, tree_cover)
	var forest_start := hexes.size() - roundi(hexes.size() * FOREST_SHARE)
	for hex in by_tree_cover.slice(forest_start):
		map.forests[hex] = true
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


## For testing only: three bands from the top of the map down. Taken from the
## land itself, so saves need nothing new. Needs a real climate model later.
func get_climate(hex: Vector2i) -> Climate:
	if _top_row > _bottom_row:
		for each: Vector2i in soil.keys() + mountains.keys():
			_top_row = mini(_top_row, each.y)
			_bottom_row = maxi(_bottom_row, each.y)
	var height := _bottom_row - _top_row + 1
	var band := floori(3.0 * (hex.y - _top_row) / height)
	return clampi(band, 0, 2) as Climate


static func _sample_noise(hexes: Array[Vector2i], noise_seed: int) -> Dictionary[Vector2i, float]:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = NOISE_FREQUENCY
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
