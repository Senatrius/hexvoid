class_name DelveModels
## The entrances of delves on the map of the world, one for each [enum DelveDef.Look].

## Where models that replace these shapes are, see [ModelNames].
const FOLDER := "delves"
const P := preload("res://map/models/map_palette.gd")
const ICE := Color("bfe0ee")
const SAND := Color("d9bd82")
const MOSS := Color("5f7f42")
const GOLD := Color("dcb24a")


## A dark way down between timbers, with a cart on its rails.
static func mine() -> ArrayMesh:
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
	model.prism(Vector3(0, 0.15, 0.42), 0.07, 0.0, 0.07, 5, GOLD)
	return model.build()


## A hole in a wall of ice, with spikes around it.
static func ice_cave() -> ArrayMesh:
	var model := LowPoly.new()
	var random := RandomNumberGenerator.new()
	random.seed = 8
	model.crag(Vector3(0, 0, -0.16), 0.42, 0.56, ICE.darkened(0.14), Color.WHITE, random, 7)
	model.prism(Vector3(0, 0, 0.13), 0.17, 0.08, 0.34, 6, P.DARK.lerp(Color("2f5f8a"), 0.5))
	var spikes: Array[Vector3] = [Vector3(-0.25, 0.34, 0.16), Vector3(0.24, 0.42, 0.14),
			Vector3(-0.38, 0.2, 0.3), Vector3(0.37, 0.18, 0.32), Vector3(0.16, 0.12, 0.42)]
	for spike in spikes:
		model.prism(Vector3(spike.x, 0, spike.z), 0.07, 0.0, spike.y, 5, ICE)
	return model.build()


## A stepped tomb with a golden tip and a dark door between two pillars.
static func tomb() -> ArrayMesh:
	var model := LowPoly.new()
	for step in 4:
		var width := 0.84 - 0.2 * step
		model.box(Vector3(0, 0.14 * step, -0.12), Vector3(width, 0.14, width),
				SAND.lightened(0.07 * step))
	model.prism(Vector3(0, 0.56, -0.12), 0.1, 0.0, 0.12, 4, GOLD)
	model.box(Vector3(0, 0, 0.27), Vector3(0.28, 0.3, 0.12), SAND.darkened(0.12))
	model.box(Vector3(0, 0, 0.3), Vector3(0.15, 0.23, 0.1), P.DARK)
	for x: float in [-0.3, 0.3]:
		model.prism(Vector3(x, 0, 0.42), 0.05, 0.04, 0.34, 6, SAND.lightened(0.12))
	return model.build()


## Broken arches around a stair that goes down, under moss and young trees.
static func overgrown_ruins() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.48, 0.46, 0.03, 7, MOSS.lightened(0.1))
	model.box(Vector3(0, 0.03, 0.34), Vector3(0.3, 0.01, 0.26), P.DARK)
	for step in 3:
		model.box(Vector3(0, 0.03, 0.44 - 0.06 * step), Vector3(0.28, 0.05 - 0.015 * step, 0.05),
				P.STONE)
	for x: float in [-0.22, 0.22]:
		model.box(Vector3(x, 0.02, 0.18), Vector3(0.11, 0.56, 0.11), P.STONE)
	model.box(Vector3(0, 0.58, 0.18), Vector3(0.58, 0.09, 0.12), P.STONE.lightened(0.1))
	model.box(Vector3(-0.1, 0.67, 0.18), Vector3(0.36, 0.05, 0.14), MOSS)
	model.box(Vector3(-0.38, 0.02, 0.26), Vector3(0.1, 0.26, 0.1), P.STONE, 0.3)
	model.box(Vector3(-0.38, 0.28, 0.26), Vector3(0.12, 0.04, 0.12), MOSS, 0.3)
	model.box(Vector3(0.36, 0.02, 0.34), Vector3(0.26, 0.09, 0.1), P.STONE, 0.6)
	for spot: Vector3 in [Vector3(0.36, 0.03, -0.14), Vector3(-0.38, 0.03, -0.2)]:
		model.prism(spot, 0.03, 0.025, 0.2, 5, P.DARK_WOOD)
		model.prism(spot + Vector3(0, 0.16, 0), 0.15, 0.04, 0.24, 6, MOSS.darkened(0.12))
	return model.build()
