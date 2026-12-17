class_name StartingLayout
extends RefCounted
## What already stands on a new map: the settlers' camp, one abandoned field
## some way off, ancient ruins, and caves in the mountains. The same terrain and
## seed always give the same layout.

const FIELD_MIN_DISTANCE := 2
const FIELD_MAX_DISTANCE := 3
## How far the camp may be from the middle of the map, so there is something to
## discover in every direction.
const SETTLEMENT_MAX_DISTANCE := 4
## Trees that must stand this close to the camp, for the first lumber camp.
const TREE_MAX_DISTANCE := 3
const MIN_TREES := 3
## The first ruins can be seen from the camp, the others have to be found.
const FIRST_RUIN_DISTANCE := 4
const RUIN_COUNT := 5
const RUIN_SPACING := 7
const CAVE_COUNT := 6

var settlement_hex: Vector2i
var field_hex: Vector2i
## Set of hexes with unexplored ruins.
var ruins: Dictionary[Vector2i, bool] = {}
## What each cave holds. The player only learns this by exploring.
var caves: Dictionary[Vector2i, MineralDefinition] = {}


static func generate(terrain: TerrainMap, layout_seed: int,
		minerals: Array[MineralDefinition] = []) -> StartingLayout:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	var open_hexes: Array[Vector2i] = terrain.soil.keys().filter(
			func(hex: Vector2i) -> bool: return not terrain.forests.has(hex))
	var layout := StartingLayout.new()

	# Trying camps in random order finds one that has a usable field in range.
	for settlement in _shuffled(open_hexes, rng):
		if HexMath.distance(settlement, Vector2i.ZERO) > SETTLEMENT_MAX_DISTANCE \
				or _count_open_neighbors(terrain, settlement) < 3 \
				or _count_trees_near(terrain, settlement) < MIN_TREES:
			continue
		var fields := open_hexes.filter(func(hex: Vector2i) -> bool:
			var distance := HexMath.distance(settlement, hex)
			return distance >= FIELD_MIN_DISTANCE and distance <= FIELD_MAX_DISTANCE \
					and terrain.soil[hex] == TerrainMap.Soil.NORMAL \
					and _count_open_neighbors(terrain, hex) >= 3)
		var ruin_hexes := open_hexes.filter(func(hex: Vector2i) -> bool:
			return HexMath.distance(settlement, hex) == FIRST_RUIN_DISTANCE)
		if fields.is_empty() or ruin_hexes.size() < 2:
			continue
		layout.settlement_hex = settlement
		layout.field_hex = fields[rng.randi_range(0, fields.size() - 1)]
		ruin_hexes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return HexMath.distance(a, layout.field_hex) > HexMath.distance(b, layout.field_hex))
		layout.ruins[ruin_hexes[0]] = true
		break

	for hex in _shuffled(open_hexes, rng):
		if layout.ruins.size() >= RUIN_COUNT:
			break
		if HexMath.distance(hex, layout.settlement_hex) > FIRST_RUIN_DISTANCE \
				and layout.ruins.keys().all(func(ruin: Vector2i) -> bool:
					return HexMath.distance(hex, ruin) >= RUIN_SPACING):
			layout.ruins[hex] = true

	_fill_caves(layout, terrain, minerals, rng)
	return layout


# The minerals every map is sure to have go into the caves nearest to the camp,
# together with one random one, so finding the basic metals never takes forever.
static func _fill_caves(layout: StartingLayout, terrain: TerrainMap,
		minerals: Array[MineralDefinition], rng: RandomNumberGenerator) -> void:
	var cave_hexes := _shuffled(terrain.mountains.keys(), rng).slice(0, CAVE_COUNT)
	cave_hexes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var distance_a := HexMath.distance(a, layout.settlement_hex)
		var distance_b := HexMath.distance(b, layout.settlement_hex)
		return a < b if distance_a == distance_b else distance_a < distance_b)
	var contents := _pick_cave_contents(minerals, cave_hexes.size(), rng)
	var guaranteed := 0
	for mineral in minerals:
		if mineral.is_near_camp:
			guaranteed += mineral.guaranteed_caves
	var swap_with := rng.randi_range(0, mini(guaranteed, contents.size() - 1))
	for i in contents.size():
		# Moving the random one to any of the first places hides which is which.
		var source := i
		if i == swap_with:
			source = mini(guaranteed, contents.size() - 1)
		elif i == guaranteed:
			source = swap_with
		layout.caves[cave_hexes[i]] = contents[source]


func to_save_data() -> Dictionary:
	var cave_ids := {}
	for hex in caves:
		cave_ids[hex] = String(caves[hex].id)
	return {"settlement": settlement_hex, "field": field_hex, "ruins": ruins.keys(),
			"caves": cave_ids}


static func from_save_data(data: Dictionary, balance: FarmBalance) -> StartingLayout:
	var layout := StartingLayout.new()
	layout.settlement_hex = data.settlement
	layout.field_hex = data.field
	for hex: Vector2i in data.ruins:
		layout.ruins[hex] = true
	for hex: Vector2i in data.caves:
		var mineral := balance.find_mineral(data.caves[hex])
		if mineral != null:
			layout.caves[hex] = mineral
	return layout


# The minerals guaranteed near the camp come first. The others follow in random
# order, including those that only have to be somewhere.
static func _pick_cave_contents(minerals: Array[MineralDefinition], count: int,
		rng: RandomNumberGenerator) -> Array[MineralDefinition]:
	var contents: Array[MineralDefinition] = []
	if minerals.is_empty():
		return contents
	var weights := PackedFloat32Array()
	var elsewhere: Array[MineralDefinition] = []
	for mineral in minerals:
		weights.append(mineral.weight)
		for i in mineral.guaranteed_caves:
			if mineral.is_near_camp:
				contents.append(mineral)
			else:
				elsewhere.append(mineral)
	while contents.size() + elsewhere.size() < count:
		elsewhere.append(minerals[rng.rand_weighted(weights)])
	# Drawing them one by one shuffles with the layout's own random numbers.
	while not elsewhere.is_empty():
		contents.append(elsewhere.pop_at(rng.randi_range(0, elsewhere.size() - 1)))
	return contents.slice(0, count)


static func _count_trees_near(terrain: TerrainMap, center: Vector2i) -> int:
	return HexMath.hexes_in_range(center, TREE_MAX_DISTANCE).filter(
			func(hex: Vector2i) -> bool: return terrain.forests.has(hex)).size()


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
