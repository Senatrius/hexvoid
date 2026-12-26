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
