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
## Landmarks are found by exploring, never in the first view of the camp.
const LANDMARK_MIN_DISTANCE := 6
const LANDMARK_SPACING := 5

var settlement_hex: Vector2i
var field_hex: Vector2i
## Set of hexes with unexplored ruins.
var ruins: Dictionary[Vector2i, bool] = {}
## What each cave holds. The player only learns this by exploring.
var caves: Dictionary[Vector2i, MineralDefinition] = {}
var landmarks: Dictionary[Vector2i, LandmarkDefinition] = {}
## Road from an old road landmark, which never fades.
var old_roads: Array[Vector2i] = []
## The ice of a frozen lake: unbuildable, but crossed like road.
var ice: Array[Vector2i] = []


## Places up to [param landmark_count] different landmarks, picked by weight
## from [param landmark_kinds]. A crater changes its hex into a cave, and an oasis
## makes the soil around it rich, so this changes [param terrain].
static func generate(terrain: TerrainMap, layout_seed: int,
		minerals: Array[MineralDefinition] = [],
		landmark_kinds: Array[LandmarkDefinition] = [], landmark_count := 0) -> StartingLayout:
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
	_place_landmarks(layout, terrain, landmark_kinds, landmark_count, rng)
	return layout


static func _place_landmarks(layout: StartingLayout, terrain: TerrainMap,
		kinds: Array[LandmarkDefinition], count: int, rng: RandomNumberGenerator) -> void:
	var left := kinds.filter(func(kind: LandmarkDefinition) -> bool: return kind.weight > 0.0)
	var hexes := _shuffled(terrain.soil.keys(), rng)
	while layout.landmarks.size() < count and not left.is_empty():
		var weights := PackedFloat32Array(left.map(
				func(kind: LandmarkDefinition) -> float: return kind.weight))
		var kind: LandmarkDefinition = left.pop_at(rng.rand_weighted(weights))
		for hex in hexes:
			if kind.fits(terrain, hex) and _is_landmark_spot(layout, hex):
				layout.landmarks[hex] = kind
				_shape_land(layout, terrain, hex, kind)
				break


static func _is_landmark_spot(layout: StartingLayout, hex: Vector2i) -> bool:
	return HexMath.distance(hex, layout.settlement_hex) >= LANDMARK_MIN_DISTANCE \
			and HexMath.distance(hex, layout.field_hex) >= LANDMARK_MIN_DISTANCE \
			and not layout.ruins.has(hex) \
			and layout.landmarks.keys().all(func(other: Vector2i) -> bool:
				return HexMath.distance(hex, other) >= LANDMARK_SPACING)


static func _shape_land(layout: StartingLayout, terrain: TerrainMap, hex: Vector2i,
		kind: LandmarkDefinition) -> void:
	match kind.effect:
		LandmarkDefinition.Effect.DEPOSIT, LandmarkDefinition.Effect.OLD_DELVE:
			terrain.soil.erase(hex)
			terrain.forests.erase(hex)
			terrain.mountains[hex] = true
			layout.caves[hex] = kind.mineral
		LandmarkDefinition.Effect.RICH_SOIL:
			for near in HexMath.hexes_in_range(hex, kind.reach):
				if terrain.soil.has(near):
					terrain.soil[near] = TerrainMap.Soil.RICH
		LandmarkDefinition.Effect.OLD_ROAD:
			layout.old_roads = _find_old_road(layout, terrain, hex, roundi(kind.amount))
		LandmarkDefinition.Effect.FROZEN_LAKE:
			for near in HexMath.hexes_in_range(hex, kind.reach):
				if terrain.soil.has(near) and near != layout.settlement_hex \
						and near != layout.field_hex and not layout.ruins.has(near):
					terrain.forests.erase(near)
					layout.ice.append(near)


# The longest straight run of open land from [param start], up to [param length].
static func _find_old_road(layout: StartingLayout, terrain: TerrainMap, start: Vector2i,
		length: int) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	for direction in HexMath.neighbors(Vector2i.ZERO):
		var road: Array[Vector2i] = []
		var hex := start + direction
		while road.size() < length and terrain.soil.has(hex) and not layout.ruins.has(hex) \
				and hex != layout.settlement_hex and hex != layout.field_hex:
			road.append(hex)
			hex += direction
		if road.size() > best.size():
			best = road
	return best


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
	var landmark_ids := {}
	for hex in landmarks:
		landmark_ids[hex] = String(landmarks[hex].id)
	return {"settlement": settlement_hex, "field": field_hex, "ruins": ruins.keys(),
			"caves": cave_ids, "landmarks": landmark_ids, "old_roads": old_roads, "ice": ice}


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
	var landmark_ids: Dictionary = data.get("landmarks", {})
	for hex: Vector2i in landmark_ids:
		var kind := balance.find_landmark(landmark_ids[hex])
		if kind != null:
			layout.landmarks[hex] = kind
	for hex: Vector2i in data.get("old_roads", []):
		layout.old_roads.append(hex)
	for hex: Vector2i in data.get("ice", []):
		layout.ice.append(hex)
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
