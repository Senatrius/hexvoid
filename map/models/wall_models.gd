class_name WallModels
## Walls around the town, built in code. Each is one side of a hex, the one towards
## the player. Walls that meet share the log or tower at the corner.

## Where models that replace these shapes are, see [ModelNames].
const FOLDER := "walls"
const P := preload("res://map/models/map_palette.gd")
const SIDE := LandModels.HEX_EDGE
## Walls reach below the ground, so none hangs in the air above a river.
const FOOT := -0.16
const LOGS := 8
const LOG_WIDTH := 1.0 / LOGS
## Half as wide as the opening of a gate. Bridges fit through.
const GATE := 0.25
const STONE := Color("aaa08f")


static func palisade() -> ArrayMesh:
	var model := LowPoly.new()
	_add_logs(model, 0.0)
	return model.build()


static func palisade_gate() -> ArrayMesh:
	var model := LowPoly.new()
	_add_logs(model, GATE)
	for x: float in [-GATE, GATE]:
		model.box(Vector3(x, FOOT, SIDE), Vector3(0.09, 0.68, 0.1), P.DARK_WOOD)
	model.box(Vector3(0, 0.44, SIDE), Vector3(GATE * 2.0 + 0.24, 0.07, 0.13), P.DARK_WOOD)
	return model.build()


static func stone_wall() -> ArrayMesh:
	var model := LowPoly.new()
	_add_stones(model, -0.5, 0.5)
	_add_corners(model)
	return model.build()


static func stone_gate() -> ArrayMesh:
	var model := LowPoly.new()
	_add_stones(model, -0.5, -GATE)
	_add_stones(model, GATE, 0.5)
	_add_corners(model)
	for x: float in [-GATE - 0.04, GATE + 0.04]:
		_add_tower(model, x, 0.11, 0.78)
		model.prism(Vector3(x, FOOT + 0.78, SIDE), 0.15, 0.0, 0.2, 8, P.STORE_ROOF)
	model.box(Vector3(0, 0.36, SIDE), Vector3(GATE * 2.0, 0.14, 0.14), STONE)
	return model.build()


# Pointed logs next to each other, some a little longer. None closer to the middle
# than [param opening].
static func _add_logs(model: LowPoly, opening: float) -> void:
	for i in LOGS + 1:
		var x := -0.5 + LOG_WIDTH * i
		if absf(x) < opening + 0.02 and opening > 0.0:
			continue
		var height := 0.42 + 0.035 * (i % LOGS * 5 % 3)
		var color := P.WOOD.lightened(0.06 * (i % LOGS % 3))
		model.prism(Vector3(x, FOOT, SIDE), 0.062, 0.058, height, 6, color)
		model.prism(Vector3(x, FOOT + height, SIDE), 0.058, 0.0, 0.09, 6, color.lightened(0.15))


# A wall with a walkway and teeth on top.
static func _add_stones(model: LowPoly, from: float, to: float) -> void:
	var width := to - from
	var middle := (from + to) / 2.0
	model.box(Vector3(middle, FOOT, SIDE), Vector3(width, 0.42, 0.13), STONE)
	var teeth := roundi(width / 0.25)
	for i in teeth:
		model.box(Vector3(from + width * (i + 0.5) / teeth, FOOT + 0.42, SIDE),
				Vector3(0.12, 0.07, 0.13), STONE.lightened(0.15))


static func _add_corners(model: LowPoly) -> void:
	for x: float in [-0.5, 0.5]:
		_add_tower(model, x, 0.1, 0.56)


# Six sides, so it looks the same from every wall that ends in it.
static func _add_tower(model: LowPoly, x: float, radius: float, height: float) -> void:
	model.prism(Vector3(x, FOOT, SIDE), radius, radius * 0.95, height, 6, STONE.darkened(0.12), 0.0,
			STONE.lightened(0.15))
