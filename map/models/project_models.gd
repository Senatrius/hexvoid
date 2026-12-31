class_name ProjectModels
## Placeholder shapes for great projects, and through [WonderModels] for wonders, built
## in code. The hex the player picked is at (0, 0, 0). Give a project its own
## [member DataDef.map_model] to replace the one here.

const P := preload("res://map/models/map_palette.gd")
## From the middle of a hex to the middle of the next one in its row.
const HEX_STEP := 1.7320508
## The middle of three hexes that touch each other: (0, 0), (1, 0) and (0, 1).
const MIDDLE_OF_THREE := Vector3(HEX_STEP / 2.0, 0.0, 0.5)


static func has(id: StringName) -> bool:
	return id in [&"great_furnace", &"great_lighthouse", &"great_aqueduct",
			&"great_gate"] or WonderModels.has(id)


static func build(id: StringName) -> ArrayMesh:
	if WonderModels.has(id):
		return WonderModels.build(id)
	var model := LowPoly.new()
	match id:
		&"great_furnace":
			_furnace(model)
		&"great_lighthouse":
			_lighthouse(model)
		&"great_aqueduct":
			_aqueduct(model)
		&"great_gate":
			_gate(model)
	return model.build()


static func _furnace(model: LowPoly) -> void:
	var at := MIDDLE_OF_THREE
	model.prism(at, 1.12, 1.05, 0.2, 12, P.STONE)
	model.prism(at + Vector3(0, 0.2, 0), 0.95, 0.85, 0.7, 12, P.CRAFT_ROOF)
	model.prism(at + Vector3(0, 0.9, 0), 0.85, 0.4, 0.45, 12, P.CRAFT_ROOF.lightened(0.08))
	model.prism(at + Vector3(0, 1.35, 0), 0.34, 0.26, 0.9, 10, P.DARK_STONE)
	model.prism(at + Vector3(0, 2.25, 0), 0.32, 0.3, 0.1, 10, P.METAL, 0.0, P.FIRE)
	# The mouth, towards the player.
	model.box(at + Vector3(0, 0.2, 0.88), Vector3(0.62, 0.5, 0.16), P.DARK_STONE)
	model.box(at + Vector3(0, 0.22, 0.94), Vector3(0.42, 0.36, 0.08), P.FIRE)
	# Three pipes that lead the heat away, one to each hex.
	for i in 3:
		var angle := PI / 6.0 + TAU * i / 3.0
		var way := Vector3(cos(angle), 0, -sin(angle))
		model.box(at + way * 0.95 + Vector3(0, 0.25, 0), Vector3(0.75, 0.2, 0.2), P.METAL, angle)
		model.prism(at + way * 1.3, 0.17, 0.17, 0.62, 8, P.METAL)


static func _lighthouse(model: LowPoly) -> void:
	var at := MIDDLE_OF_THREE
	model.crag(at, 1.05, 0.35, P.DARK_STONE, P.STONE, _random(), 9)
	model.prism(at + Vector3(0, 0.1, 0), 0.78, 0.72, 0.35, 8, P.STONE)
	var heights: Array[float] = [0.45, 1.25, 2.0, 2.65]
	var widths: Array[float] = [0.58, 0.48, 0.39, 0.32]
	for i in heights.size() - 1:
		model.prism(at + Vector3(0, heights[i], 0), widths[i], widths[i + 1],
				heights[i + 1] - heights[i], 10, P.WALL if i % 2 == 0 else P.HOME_ROOF)
	model.prism(at + Vector3(0, 2.65, 0), 0.48, 0.48, 0.07, 10, P.DARK_STONE)
	model.prism(at + Vector3(0, 2.72, 0), 0.24, 0.24, 0.34, 8, P.FIRE.lightened(0.45))
	model.prism(at + Vector3(0, 3.06, 0), 0.4, 0.0, 0.36, 10, P.LEARN_ROOF)
	model.house(at + Vector3(-0.6, 0.1, 0.6), Vector3(0.5, 0.34, 0.4), P.WALL, P.HOME_ROOF, 0.4)


# Four hexes in a row, with a channel on top of the arches.
static func _aqueduct(model: LowPoly) -> void:
	var length := HEX_STEP * 4.0 - 0.1
	var middle := Vector3(HEX_STEP * 1.5, 0, 0)
	var piers := 9
	for i in piers:
		var x := middle.x + length * (float(i) / (piers - 1) - 0.5) * 0.95
		model.box(Vector3(x, 0, 0), Vector3(0.26, 0.1, 0.56), P.DARK_STONE)
		model.box(Vector3(x, 0.1, 0), Vector3(0.18, 0.75, 0.42), P.STONE)
		# Wider towards the top, which reads as arches from afar.
		model.box(Vector3(x, 0.7, 0), Vector3(0.36, 0.1, 0.42), P.STONE)
		model.box(Vector3(x, 0.8, 0), Vector3(0.55, 0.09, 0.42), P.STONE)
	model.box(middle + Vector3(0, 0.88, 0), Vector3(length, 0.14, 0.5), P.STONE.lightened(0.12))
	for z: float in [-0.21, 0.21]:
		model.box(middle + Vector3(0, 1.02, z), Vector3(length, 0.09, 0.09), P.STONE.lightened(0.12))
	model.box(middle + Vector3(0, 1.02, 0), Vector3(length, 0.04, 0.33), Color("6496ae"))
	# Where the water comes up and goes down.
	for side: float in [-0.5, 0.5]:
		model.box(middle + Vector3(length * side * 0.95, 0, 0), Vector3(0.4, 1.12, 0.62),
				P.STONE.darkened(0.08))
		model.box(middle + Vector3(length * side * 0.95, 1.12, 0), Vector3(0.24, 0.02, 0.36),
				Color("6496ae"))


# On seven hexes: two towers and an arch, with a road through the open doors.
static func _gate(model: LowPoly) -> void:
	model.prism(Vector3.ZERO, 1.62, 1.55, 0.12, 6, P.STONE.darkened(0.1), LandModels.HEX_TURN)
	model.box(Vector3(0, 0.12, 0), Vector3(1.0, 0.03, 2.9), P.STONE.lightened(0.25))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.98, 0.12, 0)
		model.box(at, Vector3(0.74, 1.95, 0.95), P.STONE)
		model.box(at + Vector3(0, 1.95, 0), Vector3(0.88, 0.14, 1.08), P.STONE.lightened(0.15))
		for x: float in [-0.32, 0.0, 0.32]:
			for z: float in [-0.44, 0.44]:
				model.box(at + Vector3(x, 2.09, z), Vector3(0.18, 0.16, 0.16), P.STONE.lightened(0.15))
		model.prism(at + Vector3(0, 2.09, 0), 0.34, 0.0, 0.75, 4, P.LEARN_ROOF, PI / 4.0)
		# A flag on each side and a door that stands open.
		model.box(at + Vector3(0, 0.75, 0.49), Vector3(0.3, 0.85, 0.03), P.HOME_ROOF)
		model.box(Vector3(side * 0.66, 0.12, 0.72), Vector3(0.09, 1.25, 0.62), P.DARK_WOOD,
				side * 0.35)
	model.box(Vector3(0, 1.4, 0), Vector3(1.3, 0.62, 0.8), P.STONE.darkened(0.05))
	model.gable(Vector3(0, 2.02, 0), Vector3(1.24, 0.4, 0.98), P.LEARN_ROOF, P.STONE)
	model.prism(Vector3(0, 1.6, 0.42), 0.17, 0.0, 0.17, 4, P.STRAW, PI / 4.0)


# The same rocks every time the game starts.
static func _random() -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	return random
