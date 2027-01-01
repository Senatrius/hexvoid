class_name WorldModels
## Small scenery for the map of the world, where one hex is a whole region. Leaves
## room at the front for what the region holds.

const P := preload("res://map/models/map_palette.gd")
const SPOTS: Array[Vector2] = [
	Vector2(-0.5, -0.25), Vector2(-0.15, -0.5), Vector2(0.25, -0.35), Vector2(0.55, -0.1),
	Vector2(-0.3, 0.08), Vector2(0.12, 0.0),
]


static func town() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.82, 0.8, 0.02, 6, P.STONE.darkened(0.1), LandModels.HEX_TURN)
	model.prism(Vector3(0.05, 0, -0.35), 0.13, 0.1, 0.75, 6, P.STONE)
	model.prism(Vector3(0.05, 0.75, -0.35), 0.17, 0.0, 0.2, 6, P.LEARN_ROOF)
	var turns: Array[float] = [0.2, -0.4, 0.5, -0.2, 0.1]
	var spots: Array[Vector2] = [Vector2(-0.48, -0.2), Vector2(0.48, -0.15), Vector2(-0.2, 0.05),
			Vector2(0.24, 0.1), Vector2(-0.52, 0.25)]
	for i in spots.size():
		model.house(Vector3(spots[i].x, 0, spots[i].y), Vector3(0.28, 0.2, 0.22), P.WALL,
				P.HOME_ROOF, turns[i])
	return model.build()


## A young settlement: a few houses and a fire.
static func village() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3(0, 0, -0.1), 0.62, 0.6, 0.02, 6, P.STRAW.darkened(0.15),
			LandModels.HEX_TURN)
	model.house(Vector3(-0.28, 0, -0.32), Vector3(0.3, 0.22, 0.24), P.WALL, P.HOME_ROOF, 0.3)
	model.house(Vector3(0.24, 0, -0.34), Vector3(0.28, 0.2, 0.22), P.WALL, P.HOME_ROOF, -0.4)
	model.house(Vector3(-0.3, 0, 0.14), Vector3(0.26, 0.18, 0.22), P.WOOD, P.CRAFT_ROOF, -0.2)
	model.prism(Vector3(0.14, 0, 0.04), 0.07, 0.0, 0.16, 5, P.FIRE)
	return model.build()


## Two tents, a rack to dry things on and a fence towards the wild.
static func outpost() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.46, 0.44, 0.02, 7, P.STRAW.darkened(0.2))
	model.gable(Vector3(-0.16, 0, 0.0), Vector3(0.26, 0.22, 0.26), P.CLOTH,
			P.CLOTH.darkened(0.2), 0.4)
	model.gable(Vector3(0.18, 0, -0.08), Vector3(0.24, 0.2, 0.24), P.CLOTH,
			P.CLOTH.darkened(0.2), -0.5)
	for x: float in [0.06, 0.32]:
		model.box(Vector3(x, 0, 0.22), Vector3(0.03, 0.2, 0.03), P.DARK_WOOD)
	model.box(Vector3(0.19, 0.18, 0.22), Vector3(0.32, 0.03, 0.03), P.DARK_WOOD)
	for x: float in [0.12, 0.2, 0.28]:
		model.box(Vector3(x, 0.06, 0.22), Vector3(0.06, 0.12, 0.02), P.WOOD)
	for i in 5:
		model.box(Vector3(-0.36 + 0.18 * i, 0, -0.34), Vector3(0.05, 0.2, 0.05), P.DARK_WOOD)
	return model.build()


## A hut and rows of white tufts.
static func outpost_fields() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.48, 0.46, 0.02, 7, P.WOOD.lightened(0.15))
	model.house(Vector3(-0.2, 0, -0.18), Vector3(0.26, 0.17, 0.2), P.WALL, P.CRAFT_ROOF, 0.3)
	for row in 3:
		for i in 5:
			var spot := Vector3(-0.28 + 0.15 * i, 0.02, 0.06 + 0.12 * row)
			model.box(spot, Vector3(0.05, 0.05, 0.05), P.GATHER_ROOF)
			model.box(spot + Vector3(0, 0.05, 0), Vector3(0.07, 0.05, 0.07), Color.WHITE)
	return model.build()


## A hut beside steps cut into white rock, and blocks ready to go.
static func outpost_quarry() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.48, 0.46, 0.02, 7, P.STONE)
	for step in 3:
		model.box(Vector3(0.14, 0.02, -0.26 + 0.1 * step),
				Vector3(0.5, 0.3 - 0.1 * step, 0.12), Color.WHITE.darkened(0.06 * step))
	model.house(Vector3(-0.27, 0, 0.05), Vector3(0.24, 0.17, 0.2), P.WALL, P.CRAFT_ROOF, 0.3)
	for spot: Vector3 in [Vector3(0.05, 0.02, 0.24), Vector3(0.22, 0.02, 0.2),
			Vector3(0.13, 0.12, 0.22)]:
		model.box(spot, Vector3(0.13, 0.1, 0.12), Color.WHITE)
	return model.build()


## A hut, barrels and a boat pulled ashore.
static func outpost_station() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.48, 0.46, 0.02, 7, P.WOOD.lightened(0.15))
	model.house(Vector3(-0.18, 0, -0.14), Vector3(0.36, 0.2, 0.24), P.WALL, P.LEARN_ROOF, 0.2)
	for spot: Vector3 in [Vector3(0.2, 0.02, -0.16), Vector3(0.32, 0.02, -0.08),
			Vector3(0.2, 0.02, 0.0)]:
		model.prism(spot, 0.055, 0.055, 0.13, 7, P.DARK_WOOD)
	model.box(Vector3(0.02, 0.02, 0.26), Vector3(0.5, 0.07, 0.15), P.WOOD, 0.15)
	model.box(Vector3(0.02, 0.09, 0.26), Vector3(0.42, 0.01, 0.09), P.DARK_WOOD, 0.15)
	model.box(Vector3(0.02, 0.09, 0.26), Vector3(0.03, 0.3, 0.03), P.DARK_WOOD, 0.15)
	return model.build()


## With a cloth over it and wheels on both sides.
static func wagon() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3(0, 0.07, 0), Vector3(0.34, 0.08, 0.18), P.WOOD)
	model.gable(Vector3(0, 0.15, 0), Vector3(0.3, 0.16, 0.2), P.CLOTH, P.CLOTH.darkened(0.1))
	for x: float in [-0.11, 0.11]:
		for z: float in [-0.11, 0.11]:
			model.box(Vector3(x, 0.0, z), Vector3(0.1, 0.1, 0.03), P.DARK_WOOD)
	return model.build()


## With one square sail. Lies a little in the water.
static func boat() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3(0, -0.02, 0), Vector3(0.34, 0.1, 0.16), P.DARK_WOOD)
	model.box(Vector3(0.2, 0.02, 0), Vector3(0.1, 0.07, 0.1), P.DARK_WOOD)
	model.box(Vector3(0, 0.08, 0), Vector3(0.025, 0.36, 0.025), P.WOOD)
	model.box(Vector3(0.02, 0.18, 0), Vector3(0.02, 0.22, 0.26), P.CLOTH)
	return model.build()


## Walls without roofs, for whatever people left behind.
static func ruined_houses() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.46, 0.44, 0.02, 7, P.STONE.darkened(0.12))
	var walls: Array[Array] = [[-0.2, -0.12, 0.26, 0.26, 0.2], [-0.2, 0.08, 0.2, 0.14, 0.2],
			[0.18, -0.1, 0.24, 0.2, -0.5], [0.2, 0.12, 0.16, 0.3, 1.1], [-0.02, 0.24, 0.2, 0.1, 0.0]]
	for wall in walls:
		model.box(Vector3(wall[0], 0.02, wall[1]), Vector3(wall[2], wall[3], 0.06),
				P.WALL.darkened(0.08), wall[4])
	model.box(Vector3(0.04, 0.02, 0.0), Vector3(0.3, 0.05, 0.05), P.DARK_WOOD, 0.7)
	return model.build()


## A dark way down between timbers, with a cart on its rails.
static func mine_entrance() -> ArrayMesh:
	var model := LowPoly.new()
	var random := RandomNumberGenerator.new()
	random.seed = 5
	model.crag(Vector3(0, 0, -0.16), 0.42, 0.62, P.DARK_STONE, P.STONE, random, 7)
	model.box(Vector3(0, 0, 0.14), Vector3(0.28, 0.3, 0.1), P.DARK)
	for x: float in [-0.17, 0.17]:
		model.box(Vector3(x, 0, 0.2), Vector3(0.05, 0.34, 0.05), P.WOOD)
	model.box(Vector3(0, 0.34, 0.2), Vector3(0.44, 0.05, 0.06), P.WOOD)
	for x: float in [-0.06, 0.06]:
		model.box(Vector3(x, 0, 0.4), Vector3(0.015, 0.02, 0.36), P.METAL)
	model.box(Vector3(0, 0.05, 0.42), Vector3(0.18, 0.1, 0.16), P.DARK_WOOD)
	model.prism(Vector3(0, 0.15, 0.42), 0.07, 0.0, 0.07, 5, Color("dcb24a"))
	return model.build()


## Steps and two pillars, with room for something in the middle.
static func shrine() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.4, 0.38, 0.06, 8, P.STONE)
	model.prism(Vector3(0, 0.06, 0), 0.28, 0.26, 0.06, 8, P.STONE.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		model.prism(Vector3(side * 0.26, 0.06, 0), 0.05, 0.045, 0.5, 6, P.STONE.lightened(0.2))
	model.prism(Vector3(0, 0.12, 0), 0.09, 0.11, 0.2, 6, P.STONE.darkened(0.1))
	return model.build()


## Some animal on four legs, in the colour it gets on the map.
static func beast() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3(0, 0.07, 0), Vector3(0.2, 0.1, 0.09), Color.WHITE)
	model.box(Vector3(0.13, 0.12, 0), Vector3(0.1, 0.08, 0.08), Color.WHITE)
	for x: float in [-0.07, 0.07]:
		for z: float in [-0.03, 0.03]:
			model.box(Vector3(x, 0, z), Vector3(0.03, 0.07, 0.03), Color.WHITE)
	return model.build()


static func leafy_woods() -> ArrayMesh:
	return _woods(false)


static func fir_woods() -> ArrayMesh:
	return _woods(true)


static func dunes() -> ArrayMesh:
	var model := LowPoly.new()
	for i in 4:
		model.gable(Vector3(-0.35 + 0.28 * i, 0, -0.45 + 0.24 * i), Vector3(0.7, 0.13, 0.26),
				Color.WHITE, Color(0.93, 0.93, 0.93), 0.3)
	return model.build()


static func _woods(are_firs: bool) -> ArrayMesh:
	var model := LowPoly.new()
	for i in SPOTS.size():
		var at := Vector3(SPOTS[i].x, 0, SPOTS[i].y)
		var size := 0.75 + 0.12 * (i % 3)
		if are_firs:
			LandModels.add_fir(model, at, size)
		else:
			LandModels.add_tree(model, at, size, i)
	return model.build()


## Winds across the region from the back to the front. Flat on the ground.
static func river() -> ArrayMesh:
	var model := LowPoly.new()
	var points: Array[Vector2] = [Vector2(0.43, -0.75), Vector2(0.2, -0.38), Vector2(0.42, 0.0),
			Vector2(0.3, 0.38), Vector2(0.43, 0.75)]
	for i in points.size() - 1:
		var way := points[i + 1] - points[i]
		var middle := (points[i] + points[i + 1]) * 0.5
		model.box(Vector3(middle.x, 0, middle.y), Vector3(0.13, 0.015, way.length() + 0.08),
				Color.WHITE, atan2(way.x, way.y))
	return model.build()


## Something to dig for, in its own colour.
static func lump() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 4
	return LowPoly.new().crag(Vector3.ZERO, 0.08, 0.13, Color.WHITE, Color.WHITE, random, 5).build()
