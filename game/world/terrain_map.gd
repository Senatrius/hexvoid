class_name TerrainMap
extends RefCounted
## The natural land: soil quality and where forests grow. Knows nothing about
## farming or costs. The same hexes, seed and shares always give the same land.

enum Soil { POOR, NORMAL, RICH }

const NOISE_FREQUENCY := 0.1
const POOR_SHARE := 0.3
const RICH_SHARE := 0.2
const FOREST_SHARE := 0.3
## How strongly forests prefer good soil. 0.0 ignores soil completely.
const FOREST_SOIL_PULL := 0.6

var soil: Dictionary[Vector2i, Soil] = {}
## Set of hexes that start out forested.
var forests: Dictionary[Vector2i, bool] = {}


static func generate(hexes: Array[Vector2i], map_seed: int) -> TerrainMap:
	var map := TerrainMap.new()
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
