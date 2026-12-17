class_name StartingLayout
extends RefCounted
## What already stands on a new map: the settlers' camp, one abandoned field
## some way off, and ancient ruins. The same terrain and seed always give the
## same layout.

const FIELD_MIN_DISTANCE := 3
const FIELD_MAX_DISTANCE := 4
const RUIN_MIN_DISTANCE := 3

var settlement_hex: Vector2i
var field_hex: Vector2i
## Set of hexes with unexplored ruins.
var ruins: Dictionary[Vector2i, bool] = {}


static func generate(terrain: TerrainMap, layout_seed: int) -> StartingLayout:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	var open_hexes: Array[Vector2i] = terrain.soil.keys().filter(
			func(hex: Vector2i) -> bool: return not terrain.forests.has(hex))
	var layout := StartingLayout.new()

	# Trying camps in random order finds one that has a usable field in range.
	for settlement in _shuffled(open_hexes, rng):
		if _count_open_neighbors(terrain, settlement) < 3:
			continue # The village needs room to grow.
		var fields := open_hexes.filter(func(hex: Vector2i) -> bool:
			var distance := HexMath.distance(settlement, hex)
			return distance >= FIELD_MIN_DISTANCE and distance <= FIELD_MAX_DISTANCE \
					and terrain.soil[hex] == TerrainMap.Soil.NORMAL \
					and _count_open_neighbors(terrain, hex) >= 3)
		if fields.is_empty():
			continue
		layout.settlement_hex = settlement
		layout.field_hex = fields[rng.randi_range(0, fields.size() - 1)]
		break

	for hex in _shuffled(open_hexes, rng):
		if HexMath.distance(hex, layout.settlement_hex) >= RUIN_MIN_DISTANCE \
				and HexMath.distance(hex, layout.field_hex) >= RUIN_MIN_DISTANCE:
			layout.ruins[hex] = true
			break
	return layout


static func _count_open_neighbors(terrain: TerrainMap, hex: Vector2i) -> int:
	var count := 0
	for neighbor in HexMath.neighbors(hex):
		if terrain.soil.has(neighbor) and not terrain.forests.has(neighbor):
			count += 1
	return count


# Array.shuffle() uses the global seed, which would make layouts unrepeatable.
static func _shuffled(hexes: Array[Vector2i], rng: RandomNumberGenerator) -> Array[Vector2i]:
	var result: Array[Vector2i] = hexes.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swapped := result[i]
		result[i] = result[j]
		result[j] = swapped
	return result
