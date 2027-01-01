class_name PropModels
## Small things that stand around buildings, built in code. They are as large as they
## would be next to a [method PlaceModels.person], which is what makes the buildings
## look large. The front of each is towards the player.

## Where models that replace these shapes are, see [ModelNames].
const FOLDER := "props"
const P := preload("res://map/models/map_palette.gd")
const SACKCLOTH := Color("b59a70")


static func crates() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3(-0.06, 0, 0), Vector3(0.11, 0.1, 0.11), P.WOOD)
	model.box(Vector3(0.07, 0, 0.02), Vector3(0.1, 0.09, 0.1), P.WOOD.lightened(0.12))
	model.box(Vector3(-0.04, 0.1, 0), Vector3(0.09, 0.08, 0.09), P.WOOD.lightened(0.2))
	return model.build()


static func barrels() -> ArrayMesh:
	var model := LowPoly.new()
	for spot: Vector3 in [Vector3(-0.07, 0, 0), Vector3(0.05, 0, -0.03), Vector3(0.01, 0, 0.08)]:
		model.prism(spot, 0.045, 0.055, 0.06, 7, P.WOOD)
		model.prism(spot + Vector3(0, 0.06, 0), 0.055, 0.045, 0.06, 7, P.WOOD, 0.0, P.DARK_WOOD)
	return model.build()


static func sacks() -> ArrayMesh:
	var model := LowPoly.new()
	for spot: Vector3 in [Vector3(-0.07, 0, 0), Vector3(0.05, 0, 0.02), Vector3(0, 0, 0.09)]:
		model.prism(spot, 0.055, 0.03, 0.09, 6, SACKCLOTH)
	return model.build()


## Two wheels, a load and shafts to pull it by.
static func cart() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3(0, 0.06, 0), Vector3(0.26, 0.05, 0.15), P.WOOD)
	model.box(Vector3(0, 0.11, 0), Vector3(0.2, 0.05, 0.11), P.STRAW)
	for z: float in [-0.09, 0.09]:
		model.box(Vector3(0, 0, z), Vector3(0.12, 0.12, 0.02), P.DARK_WOOD)
	for z: float in [-0.05, 0.05]:
		model.box(Vector3(0.2, 0.07, z), Vector3(0.16, 0.015, 0.015), P.DARK_WOOD)
	return model.build()


static func bush() -> ArrayMesh:
	var model := LowPoly.new()
	for spot: Vector3 in [Vector3(-0.05, 0, 0), Vector3(0.07, 0, 0.03)]:
		model.prism(spot, 0.08, 0.05, 0.09, 6, P.LEAVES.lightened(spot.x))
	return model.build()


static func tree() -> ArrayMesh:
	var model := LowPoly.new()
	LandModels.add_tree(model, Vector3.ZERO, 0.62, 0.0)
	return model.build()


## Rows of green in dark earth.
static func vegetables() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3.ZERO, Vector3(0.36, 0.02, 0.24), P.DARK_WOOD)
	for z: float in [-0.07, 0.0, 0.07]:
		model.box(Vector3(0, 0.02, z), Vector3(0.3, 0.03, 0.035), P.LEAVES.lightened(0.15 + z))
	return model.build()


static func washing_line() -> ArrayMesh:
	var model := LowPoly.new()
	for x: float in [-0.17, 0.17]:
		model.box(Vector3(x, 0, 0), Vector3(0.02, 0.19, 0.02), P.DARK_WOOD)
	model.box(Vector3(0, 0.175, 0), Vector3(0.34, 0.008, 0.008), P.DARK_WOOD)
	var cloths: Array[Color] = [P.CLOTH.lightened(0.4), P.HOME_ROOF, P.LEARN_ROOF]
	for i in cloths.size():
		model.box(Vector3(-0.1 + 0.1 * i, 0.08, 0), Vector3(0.07, 0.095, 0.012),
				cloths[i].lightened(0.2))
	return model.build()


static func well() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.08, 0.08, 0.07, 8, P.STONE, 0.0, P.DARK)
	for x: float in [-0.08, 0.08]:
		model.box(Vector3(x, 0, 0), Vector3(0.02, 0.18, 0.02), P.DARK_WOOD)
	model.gable(Vector3(0, 0.17, 0), Vector3(0.24, 0.07, 0.17), P.WOOD, P.WOOD)
	return model.build()


static func hay() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.12, 0.09, 0.1, 7, P.STRAW)
	model.prism(Vector3(0, 0.1, 0), 0.09, 0.0, 0.08, 7, P.STRAW.lightened(0.1))
	return model.build()


static func shed() -> ArrayMesh:
	var model := LowPoly.new()
	model.house(Vector3.ZERO, Vector3(0.24, 0.15, 0.19), P.WOOD, P.DARK_WOOD)
	return model.build()


static func firewood() -> ArrayMesh:
	var model := LowPoly.new()
	for spot: Vector3 in [Vector3(0, 0, -0.04), Vector3(0, 0, 0.04), Vector3(0, 0.06, 0)]:
		model.box(spot, Vector3(0.22, 0.06, 0.065), P.WOOD.lightened(spot.y * 2.0))
	return model.build()


## A low fence with two rails.
static func fence() -> ArrayMesh:
	var model := LowPoly.new()
	for x: float in [-0.2, 0.0, 0.2]:
		model.box(Vector3(x, 0, 0), Vector3(0.025, 0.11, 0.025), P.DARK_WOOD)
	for y: float in [0.035, 0.08]:
		model.box(Vector3(0, y, 0), Vector3(0.42, 0.018, 0.015), P.WOOD)
	return model.build()


static func hedge() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3.ZERO, Vector3(0.36, 0.09, 0.08), P.LEAVES)
	return model.build()


static func statue() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3.ZERO, Vector3(0.12, 0.09, 0.12), P.STONE)
	model.prism(Vector3(0, 0.09, 0), 0.04, 0.025, 0.15, 6, P.STONE.lightened(0.25))
	model.prism(Vector3(0, 0.24, 0), 0.03, 0.02, 0.05, 6, P.STONE.lightened(0.25))
	return model.build()
