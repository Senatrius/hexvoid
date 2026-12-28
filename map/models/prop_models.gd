class_name PropModels
## Small things that stand around buildings, built in code. They are as large as they
## would be next to a [method PlaceModels.person], which is what makes the buildings
## look large. Each function adds one to a model, with its front turned to
## [param turn].

const P := preload("res://map/models/map_palette.gd")
const SACKCLOTH := Color("b59a70")


static func crates(model: LowPoly, at: Vector3, turn: float) -> void:
	_box(model, at, turn, Vector3(-0.06, 0, 0), Vector3(0.11, 0.1, 0.11), P.WOOD)
	_box(model, at, turn, Vector3(0.07, 0, 0.02), Vector3(0.1, 0.09, 0.1), P.WOOD.lightened(0.12))
	_box(model, at, turn, Vector3(-0.04, 0.1, 0), Vector3(0.09, 0.08, 0.09), P.WOOD.lightened(0.2))


static func barrels(model: LowPoly, at: Vector3, turn: float) -> void:
	for spot: Vector3 in [Vector3(-0.07, 0, 0), Vector3(0.05, 0, -0.03), Vector3(0.01, 0, 0.08)]:
		var place := at + spot.rotated(Vector3.UP, turn)
		model.prism(place, 0.045, 0.055, 0.06, 7, P.WOOD)
		model.prism(place + Vector3(0, 0.06, 0), 0.055, 0.045, 0.06, 7, P.WOOD, 0.0, P.DARK_WOOD)


static func sacks(model: LowPoly, at: Vector3, turn: float) -> void:
	for spot: Vector3 in [Vector3(-0.07, 0, 0), Vector3(0.05, 0, 0.02), Vector3(0, 0, 0.09)]:
		model.prism(at + spot.rotated(Vector3.UP, turn), 0.055, 0.03, 0.09, 6, SACKCLOTH, turn)


## Two wheels, a load and shafts to pull it by.
static func cart(model: LowPoly, at: Vector3, turn: float) -> void:
	_box(model, at, turn, Vector3(0, 0.06, 0), Vector3(0.26, 0.05, 0.15), P.WOOD)
	_box(model, at, turn, Vector3(0, 0.11, 0), Vector3(0.2, 0.05, 0.11), P.STRAW)
	for z: float in [-0.09, 0.09]:
		_box(model, at, turn, Vector3(0, 0, z), Vector3(0.12, 0.12, 0.02), P.DARK_WOOD)
	for z: float in [-0.05, 0.05]:
		_box(model, at, turn, Vector3(0.2, 0.07, z), Vector3(0.16, 0.015, 0.015), P.DARK_WOOD)


static func bush(model: LowPoly, at: Vector3, turn: float) -> void:
	for spot: Vector3 in [Vector3(-0.05, 0, 0), Vector3(0.07, 0, 0.03)]:
		model.prism(at + spot.rotated(Vector3.UP, turn), 0.08, 0.05, 0.09, 6,
				P.LEAVES.lightened(spot.x), turn)


static func tree(model: LowPoly, at: Vector3, turn: float) -> void:
	LandModels.add_tree(model, at, 0.62, turn)


## Rows of green in dark earth.
static func vegetables(model: LowPoly, at: Vector3, turn: float) -> void:
	_box(model, at, turn, Vector3.ZERO, Vector3(0.36, 0.02, 0.24), P.DARK_WOOD)
	for z: float in [-0.07, 0.0, 0.07]:
		_box(model, at, turn, Vector3(0, 0.02, z), Vector3(0.3, 0.03, 0.035),
				P.LEAVES.lightened(0.15 + z))


static func washing_line(model: LowPoly, at: Vector3, turn: float) -> void:
	for x: float in [-0.17, 0.17]:
		_box(model, at, turn, Vector3(x, 0, 0), Vector3(0.02, 0.19, 0.02), P.DARK_WOOD)
	_box(model, at, turn, Vector3(0, 0.175, 0), Vector3(0.34, 0.008, 0.008), P.DARK_WOOD)
	var cloths: Array[Color] = [P.CLOTH.lightened(0.4), P.HOME_ROOF, P.LEARN_ROOF]
	for i in cloths.size():
		_box(model, at, turn, Vector3(-0.1 + 0.1 * i, 0.08, 0), Vector3(0.07, 0.095, 0.012),
				cloths[i].lightened(0.2))


static func well(model: LowPoly, at: Vector3, turn: float) -> void:
	model.prism(at, 0.08, 0.08, 0.07, 8, P.STONE, turn, P.DARK)
	for x: float in [-0.08, 0.08]:
		_box(model, at, turn, Vector3(x, 0, 0), Vector3(0.02, 0.18, 0.02), P.DARK_WOOD)
	model.gable(at + Vector3(0, 0.17, 0), Vector3(0.24, 0.07, 0.17), P.WOOD, P.WOOD, turn)


static func hay(model: LowPoly, at: Vector3, turn: float) -> void:
	model.prism(at, 0.12, 0.09, 0.1, 7, P.STRAW, turn)
	model.prism(at + Vector3(0, 0.1, 0), 0.09, 0.0, 0.08, 7, P.STRAW.lightened(0.1), turn)


static func shed(model: LowPoly, at: Vector3, turn: float) -> void:
	model.house(at, Vector3(0.24, 0.15, 0.19), P.WOOD, P.DARK_WOOD, turn)


static func firewood(model: LowPoly, at: Vector3, turn: float) -> void:
	for spot: Vector3 in [Vector3(0, 0, -0.04), Vector3(0, 0, 0.04), Vector3(0, 0.06, 0)]:
		_box(model, at, turn, spot, Vector3(0.22, 0.06, 0.065), P.WOOD.lightened(spot.y * 2.0))


## A low fence with two rails.
static func fence(model: LowPoly, at: Vector3, turn: float) -> void:
	for x: float in [-0.2, 0.0, 0.2]:
		_box(model, at, turn, Vector3(x, 0, 0), Vector3(0.025, 0.11, 0.025), P.DARK_WOOD)
	for y: float in [0.035, 0.08]:
		_box(model, at, turn, Vector3(0, y, 0), Vector3(0.42, 0.018, 0.015), P.WOOD)


static func hedge(model: LowPoly, at: Vector3, turn: float) -> void:
	_box(model, at, turn, Vector3.ZERO, Vector3(0.36, 0.09, 0.08), P.LEAVES)


static func statue(model: LowPoly, at: Vector3, turn: float) -> void:
	_box(model, at, turn, Vector3.ZERO, Vector3(0.12, 0.09, 0.12), P.STONE)
	model.prism(at + Vector3(0, 0.09, 0), 0.04, 0.025, 0.15, 6, P.STONE.lightened(0.25), turn)
	model.prism(at + Vector3(0, 0.24, 0), 0.03, 0.02, 0.05, 6, P.STONE.lightened(0.25), turn)


static func _box(model: LowPoly, at: Vector3, turn: float, offset: Vector3, size: Vector3,
		color: Color) -> void:
	model.box(at + offset.rotated(Vector3.UP, turn), size, color, turn)
