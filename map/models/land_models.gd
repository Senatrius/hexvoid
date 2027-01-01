class_name LandModels
## The land itself, built in code: hexes, water, mountains, trees and crops.
## White parts take the colour they get on the map.

## Where models that replace these shapes are, see [ModelNames].
const FOLDER := "land"
## Turns a six-sided shape so it fits the hex grid.
const HEX_TURN := PI / 6.0
const ROWS_OF_CROPS := 7
const SHADE_SIDES := 18
## From the middle of a hex to the middle of a side.
const HEX_EDGE := 0.8660254
const DOTS_OF_TRAIL := 3
const BRIDGE_WIDTH := 0.34
## The same for a landing, whose sides are as long as a bridge is wide.
const LANDING_EDGE := BRIDGE_WIDTH * HEX_EDGE
## How many trees stand in each ring around the middle of a hex, and how far out. The
## last ring reaches the edge, so forests next to each other become one.
const RINGS_OF_TREES: Dictionary[float, int] = {0.0: 1, 0.4: 6, 0.78: 11}


## With only a faint line around it, so the land reads as one and not as tiles.
static func ground() -> ArrayMesh:
	return LowPoly.new() \
			.prism(Vector3(0, -0.12, 0), 1.0, 1.0, 0.11, 6, Color(0.9, 0.9, 0.9), HEX_TURN) \
			.prism(Vector3(0, -0.01, 0), 1.0, 0.985, 0.01, 6, Color(0.95, 0.95, 0.95), HEX_TURN,
					Color.WHITE).build()


## The layers of earth at the edge of the known land.
static func earth() -> ArrayMesh:
	return LowPoly.new() \
			.prism(Vector3(0, -0.45, 0), 0.985, 0.985, 0.33, 6, Color("8c725a"), HEX_TURN) \
			.prism(Vector3(0, -0.8, 0), 0.93, 0.985, 0.35, 6, Color("705a4a"), HEX_TURN) \
			.prism(Vector3(0, -1.05, 0), 0.8, 0.93, 0.25, 6, Color("5d4e44"), HEX_TURN).build()


## Reaches a little further than the hex, so rivers have no seams. Its material needs
## to know where the shores are, see [method MapLayer.get_shore_mask].
static func water() -> ArrayMesh:
	return _water(preload("res://map/models/water_material.tres"))


static func ice() -> ArrayMesh:
	return _water(LowPoly.MATERIAL)


static func _water(material: Material) -> ArrayMesh:
	return LowPoly.new().prism(
			Vector3(0, -0.3, 0), 1.0, 1.0, 0.14, 6, Color.WHITE, HEX_TURN).build(material)


static func fog() -> ArrayMesh:
	return LowPoly.new().prism(
			Vector3(0, -0.3, 0), 0.985, 0.95, 0.2, 6, Color.WHITE, HEX_TURN).build()


## Lies on the ground and covers the whole hex, so a town or farmland next to more of
## it becomes one. Has the same faint line around it as the ground.
static func paving() -> ArrayMesh:
	return LowPoly.new().prism(
			Vector3.ZERO, 1.0, 0.985, 0.012, 6, Color(0.95, 0.95, 0.95), HEX_TURN,
			Color.WHITE).build()


## The soft darkness around the foot of things, which makes them sit on the ground.
## Under any light, and much cheaper than working it out for every pixel.
static func shade() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for i in SHADE_SIDES:
		var from := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SHADE_SIDES)
		var to := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / SHADE_SIDES)
		_add_shade(surface, [Vector3.ZERO, to * 0.55, from * 0.55], [0.3, 0.24, 0.24])
		_add_shade(surface, [from * 0.55, to * 0.55, to * 0.92], [0.24, 0.24, 0.0])
		_add_shade(surface, [from * 0.55, to * 0.92, from * 0.92], [0.24, 0.0, 0.0])
	surface.set_material(preload("res://map/models/shade_material.tres"))
	return surface.commit()


static func mountain(variant: int) -> ArrayMesh:
	var random := _random(variant)
	var model := LowPoly.new()
	model.crag(Vector3(random.randf_range(-0.12, 0.12), 0, -0.05), 0.68, 1.0 + 0.18 * variant,
			MapPalette.DARK_STONE.lightened(0.12), MapPalette.SNOW, random)
	for x: float in [-0.42, 0.42]:
		model.crag(Vector3(x, 0, 0.18), 0.4, random.randf_range(0.5, 0.65),
				MapPalette.DARK_STONE.lightened(0.12), MapPalette.DARK_STONE.lightened(0.25), random)
	return model.build()


static func forest(variant: int, are_firs: bool) -> ArrayMesh:
	var random := _random(variant)
	var model := LowPoly.new()
	for radius in RINGS_OF_TREES:
		var count := RINGS_OF_TREES[radius]
		for i in count:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + random.randf() * 0.5) / count)
			var at := way * (radius + random.randf_range(-0.06, 0.06))
			var size := random.randf_range(0.6, 0.95)
			if are_firs:
				add_fir(model, at, size)
			else:
				add_tree(model, at, size, random.randf() * TAU)
	return model.build()


static func crops() -> ArrayMesh:
	var model := LowPoly.new()
	for i in ROWS_OF_CROPS:
		var x := lerpf(-0.66, 0.66, float(i) / (ROWS_OF_CROPS - 1))
		model.box(Vector3(x, 0, 0), Vector3(0.15, 0.2, 1.5 - absf(x) * 1.1), Color.WHITE)
	return model.build()


## A few stones, or heaps of sand.
static func heaps(variant: int) -> ArrayMesh:
	var random := _random(variant)
	var model := LowPoly.new()
	for spot: Vector2 in [Vector2(-0.32, 0.2), Vector2(0.3, 0.26), Vector2(0.04, -0.3)]:
		model.crag(Vector3(spot.x, 0, spot.y), random.randf_range(0.13, 0.2),
				random.randf_range(0.12, 0.2), Color.WHITE, Color.WHITE, random, 5)
	return model.build()


## From the middle of a hex to the edge towards the player.
static func road() -> ArrayMesh:
	return LowPoly.new().box(Vector3(0, 0, 0.433), Vector3(0.2, 0.02, 0.87), Color.WHITE) \
			.prism(Vector3.ZERO, 0.1, 0.1, 0.02, 8, Color.WHITE).build()


## The same way as a [method road], but only hinted at with dots, like a path on a
## paper map. For land that is covered by what grows there.
##
## One dot is in the middle and one on the edge, so ways that meet share them.
static func trail() -> ArrayMesh:
	var model := LowPoly.new()
	for i in DOTS_OF_TRAIL + 1:
		var at := Vector3(0, 0, HEX_EDGE * i / DOTS_OF_TRAIL)
		model.prism(at, 0.066, 0.066, 0.005, 10, Color(0.6, 0.48, 0.37))
		model.prism(at + Vector3(0, 0.006, 0), 0.05, 0.05, 0.005, 10, Color.WHITE)
	return model.build(preload("res://map/models/trail_material.tres"))


## The same way through water, as flat stones to step on. Shared like the dots of a
## [method trail].
static func ford() -> ArrayMesh:
	var model := LowPoly.new()
	for i in DOTS_OF_TRAIL + 1:
		var at := Vector3(0, -0.2, HEX_EDGE * i / DOTS_OF_TRAIL)
		model.prism(at, 0.12, 0.1, 0.09, 7, Color(0.9, 0.9, 0.9), 0.0, Color.WHITE)
	return model.build()


## From the middle of a hex of water to the edge towards the player.
static func bridge() -> ArrayMesh:
	return _bridge(0.0, 6)


## The same, but from the edge of a [method landing].
static func bridge_from_landing() -> ArrayMesh:
	return _bridge(LANDING_EDGE, 4)


## Where bridges meet. Each of its six sides is as wide as a bridge.
static func landing() -> ArrayMesh:
	var corner := LANDING_EDGE / cos(PI / 6.0)
	return LowPoly.new().prism(Vector3(0, -0.06, 0), corner, corner, 0.05, 6,
			MapPalette.WOOD.lightened(0.04), HEX_TURN).build()


## Along the side of a [method landing] towards the player.
static func landing_railing() -> ArrayMesh:
	return LowPoly.new().box(Vector3(0, -0.06, LANDING_EDGE), Vector3(BRIDGE_WIDTH, 0.13, 0.03),
			MapPalette.DARK_WOOD).build()


static func _bridge(start: float, planks: int) -> ArrayMesh:
	var model := LowPoly.new()
	var step := (HEX_EDGE - start) / planks
	for i in planks:
		model.box(Vector3(0, -0.06, start + step * (i + 0.5)),
				Vector3(BRIDGE_WIDTH, 0.05, step * 0.83),
				MapPalette.WOOD if i % 2 == 0 else MapPalette.WOOD.lightened(0.08))
	for side: float in [-0.5, 0.5]:
		model.box(Vector3(side * BRIDGE_WIDTH, -0.06, (start + HEX_EDGE) / 2.0),
				Vector3(0.03, 0.13, HEX_EDGE - start), MapPalette.DARK_WOOD)
	return model.build()


## Low stone walls around a channel. The water in it is separate, for its colour.
static func channel_middle() -> ArrayMesh:
	return LowPoly.new().prism(Vector3.ZERO, 0.3, 0.27, 0.06, 6, MapPalette.STONE).build()


static func channel_middle_water() -> ArrayMesh:
	return LowPoly.new().prism(Vector3(0, 0.05, 0), 0.17, 0.17, 0.02, 6, Color.WHITE).build()


static func channel_arm() -> ArrayMesh:
	return LowPoly.new().box(Vector3(0, 0, 0.5), Vector3(0.42, 0.055, 0.74), MapPalette.STONE).build()


static func channel_arm_water() -> ArrayMesh:
	return LowPoly.new().box(Vector3(0, 0.045, 0.46), Vector3(0.22, 0.02, 0.86), Color.WHITE).build()


static func _add_shade(surface: SurfaceTool, corners: Array[Vector3],
		opacities: Array[float]) -> void:
	for i in corners.size():
		surface.set_color(Color(0.13, 0.16, 0.2, opacities[i]))
		surface.add_vertex(corners[i] + Vector3(0.0, 0.025, 0.0))


static func add_tree(model: LowPoly, at: Vector3, size: float, turn: float) -> void:
	model.prism(at, 0.05 * size, 0.04 * size, 0.2 * size, 5, MapPalette.TRUNK)
	var leaves := MapPalette.LEAVES
	model.prism(at + Vector3(0, 0.16, 0) * size, 0.13 * size, 0.25 * size, 0.13 * size, 6,
			leaves.darkened(0.08), turn)
	model.prism(at + Vector3(0, 0.29, 0) * size, 0.25 * size, 0.18 * size, 0.17 * size, 6,
			leaves, turn)
	model.prism(at + Vector3(0, 0.46, 0) * size, 0.18 * size, 0.0, 0.09 * size, 6,
			leaves.lightened(0.08), turn)


static func add_fir(model: LowPoly, at: Vector3, size: float) -> void:
	model.prism(at, 0.05 * size, 0.04 * size, 0.14 * size, 5, MapPalette.TRUNK)
	model.prism(at + Vector3(0, 0.1, 0) * size, 0.24 * size, 0.0, 0.34 * size, 6,
			MapPalette.NEEDLES)
	model.prism(at + Vector3(0, 0.28, 0) * size, 0.18 * size, 0.0, 0.3 * size, 6,
			MapPalette.NEEDLES.lightened(0.1), 0.5)


# The same shapes every time the game starts.
static func _random(variant: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = variant + 1
	return random
