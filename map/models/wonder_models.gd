class_name WonderModels
## Placeholder shapes for wonders, built in code. The hex their ruin is placed by is at
## (0, 0, 0). Give a wonder its own [member DataDef.map_model] to replace the one here.

const P := preload("res://map/models/map_palette.gd")
const HEX_STEP := ProjectModels.HEX_STEP
## The middle of three hexes that touch each other.
const OF_THREE := ProjectModels.MIDDLE_OF_THREE
## The middle of four hexes in a row, the front one of two for the ridge.
const OF_ROW := Vector3(HEX_STEP * 1.5, 0.0, 0.0)

const ICE := Color("bcd9e6")
const DEEP_ICE := Color("4f86a8")
const LAVA := Color("e0622f")
const SAND := Color("d9bf8c")
const SANDSTONE := Color("cda976")
const WATER := Color("6496ae")
const MOSS := Color("7d9a72")
const GOLD := Color("dcb24a")
const CRYSTAL := Color("8fd3c8")


static func has(id: StringName) -> bool:
	return _get_all().has(id)


static func build(id: StringName) -> ArrayMesh:
	var model := LowPoly.new()
	model.place = _get_place(id)
	_get_all()[id].call(model)
	return model.build()


# A little smaller around the middle, so nothing sticks out over the land next to it.
static func _get_place(id: StringName) -> Transform3D:
	var middle := Vector3.ZERO
	var size := Vector3(0.88, 0.95, 0.88)
	if id == &"the_ridge":
		middle = OF_ROW
		size = Vector3(0.9, 1.0, 0.9)
	elif id == &"ice_fissure":
		middle = OF_ROW
		size = Vector3(0.88, 1.0, 0.6)
	elif id in [&"burning_spire", &"ancient_vaults", &"forgotten_lighthouse",
			&"ancient_observatory", &"hidden_grotto"]:
		middle = OF_THREE
		size = Vector3(0.76, 0.95, 0.76)
	return Transform3D(Basis.from_scale(size), middle - middle * size)


static func _get_all() -> Dictionary[StringName, Callable]:
	return {
		&"ice_fissure": _ice_fissure, &"burning_spire": _burning_spire,
		&"halls_of_the_mountain_king": _halls, &"eternal_tree": _tree,
		&"healing_oasis": _oasis, &"buried_city": _buried_city,
		&"the_great_hall": _great_hall, &"ancient_vaults": _vaults,
		&"sunken_city": _sunken_city, &"golden_meadows": _meadows,
		&"forgotten_lighthouse": _lighthouse, &"the_ridge": _ridge,
		&"temple_of_knowledge": _temple, &"lost_city": _lost_city,
		&"grand_bazaar": _bazaar, &"old_port": _port,
		&"ancient_observatory": _observatory, &"hidden_grotto": _grotto,
	}


# --- Cold land and mountains ---

# A crack in the ice, deep blue inside, with cold stores cut into its sides.
static func _ice_fissure(model: LowPoly) -> void:
	var random := _random()
	model.box(OF_ROW, Vector3(6.2, 0.04, 0.5), DEEP_ICE)
	for i in 9:
		var x := OF_ROW.x + (i - 4) * 0.72
		for side: float in [-1.0, 1.0]:
			model.crag(Vector3(x + side * 0.15, 0, side * 0.52), 0.46,
					random.randf_range(0.7, 1.5) * (1.25 if side < 0.0 else 0.6), ICE,
					P.SNOW, random, 5)
	for x: float in [-1.6, 0.0, 1.6]:
		model.box(OF_ROW + Vector3(x, 0, -0.16), Vector3(0.34, 0.55, 0.1), P.DARK_WOOD)
		model.box(OF_ROW + Vector3(x, 0.55, -0.16), Vector3(0.46, 0.08, 0.16), P.WOOD)


static func _burning_spire(model: LowPoly) -> void:
	var random := _random()
	model.crag(OF_THREE, 1.35, 1.5, P.DARK_STONE, P.DARK, random, 9)
	model.prism(OF_THREE + Vector3(0, 0.7, 0), 0.72, 0.34, 2.3, 7, P.DARK, 0.3)
	model.prism(OF_THREE + Vector3(0, 3.0, 0), 0.38, 0.0, 0.75, 7, LAVA, 0.3)
	# Glowing cracks down the side.
	for i in 4:
		var angle := 0.5 + i * 0.75
		var way := Vector3(cos(angle), 0, sin(angle))
		for step in 3:
			model.box(OF_THREE + way * (0.62 - step * 0.1) + Vector3(0, 0.95 + step * 0.6, 0),
					Vector3(0.09, 0.5, 0.09), LAVA, -angle)
	for angle: float in [0.4, 2.7]:
		model.prism(OF_THREE + Vector3(cos(angle), 0, sin(angle)) * 1.2, 0.22, 0.16, 0.6, 6,
				P.CRAFT_ROOF, 0.0, LAVA)


# A gate into the mountain, as high as a tower.
static func _halls(model: LowPoly) -> void:
	var random := _random()
	model.crag(Vector3(0, 0, -0.75), 1.7, 3.6, P.STONE.darkened(0.12), P.SNOW, random, 9)
	for side: float in [-1.0, 1.0]:
		model.crag(Vector3(side * 1.55, 0, -0.35), 0.95, 2.1, P.STONE.darkened(0.12), P.SNOW,
				random, 7)
	model.box(Vector3(0, 0, 0.65), Vector3(1.9, 1.7, 0.6), P.STONE)
	model.gable(Vector3(0, 1.7, 0.65), Vector3(2.15, 0.65, 0.8), P.STONE.lightened(0.12),
			P.STONE)
	model.box(Vector3(0, 0.15, 0.96), Vector3(0.72, 1.2, 0.04), P.DARK)
	model.box(Vector3(0, 0.15, 0.99), Vector3(0.4, 0.85, 0.03), P.FIRE)
	for x: float in [-0.78, -0.5, 0.5, 0.78]:
		model.prism(Vector3(x, 0.1, 1.08), 0.11, 0.09, 1.6, 6, P.STONE.lightened(0.2))
	for step in 3:
		model.box(Vector3(0, 0, 1.2 + step * 0.17), Vector3(1.7 - step * 0.1,
				0.15 - step * 0.045, 0.2), P.STONE.lightened(0.1))
	model.prism(Vector3(0, 2.0, 1.06), 0.16, 0.16, 0.05, 6, GOLD)


# An old quarry in steps along a whole crest, with ore showing in its walls.
static func _ridge(model: LowPoly) -> void:
	var random := _random()
	for i in 5:
		model.crag(OF_ROW + Vector3((i - 2) * 1.05, 0, -1.2), 0.95,
				random.randf_range(2.4, 3.3), P.STONE.darkened(0.08), P.SNOW, random, 7)
	for step in 4:
		model.box(OF_ROW + Vector3(0, 0, 0.45 - step * 0.36),
				Vector3(5.9 - step * 0.55, 0.22 + step * 0.36, 0.4),
				P.STONE.lightened(0.05 + step * 0.06))
	var ores: Array[Color] = [GOLD, Color("b8643c"), Color("5d6a75"), GOLD, Color("c9d2d8")]
	for i in ores.size():
		model.prism(OF_ROW + Vector3((i - 2) * 1.1, 0.22, 0.5), 0.2, 0.05, 0.4, 5, ores[i])
	for x: float in [-1.8, 1.7]:
		model.box(OF_ROW + Vector3(x, 0.2, 0.3), Vector3(0.09, 1.5, 0.09), P.WOOD)
		model.box(OF_ROW + Vector3(x + 0.3, 1.62, 0.3), Vector3(0.85, 0.08, 0.08), P.WOOD)
		model.box(OF_ROW + Vector3(x + 0.66, 0.95, 0.3), Vector3(0.22, 0.2, 0.2),
				P.STONE.lightened(0.2))


static func _lighthouse(model: LowPoly) -> void:
	model.crag(OF_THREE, 1.3, 1.5, P.DARK_STONE, P.STONE, _random(), 9)
	model.prism(OF_THREE + Vector3(0, 0.75, 0), 0.68, 0.62, 0.7, 8, P.STONE)
	model.prism(OF_THREE + Vector3(0, 1.45, 0), 0.52, 0.42, 1.0, 8, P.STONE.lightened(0.15))
	model.prism(OF_THREE + Vector3(0, 2.45, 0), 0.52, 0.52, 0.09, 8, P.DARK_STONE)
	model.prism(OF_THREE + Vector3(0, 2.54, 0), 0.32, 0.27, 0.6, 8, P.STONE.lightened(0.15))
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		model.box(OF_THREE + way * 0.4 + Vector3(0, 3.14, 0), Vector3(0.08, 0.4, 0.08), P.STONE)
	model.prism(OF_THREE + Vector3(0, 3.14, 0), 0.24, 0.0, 0.55, 6, P.FIRE.lightened(0.3))


static func _observatory(model: LowPoly) -> void:
	model.crag(OF_THREE, 1.3, 1.2, P.DARK_STONE, P.STONE, _random(), 9)
	model.prism(OF_THREE + Vector3(0, 0.6, 0), 0.85, 0.8, 1.0, 12, P.WALL)
	model.prism(OF_THREE + Vector3(0, 1.6, 0), 0.92, 0.92, 0.1, 12, GOLD)
	model.prism(OF_THREE + Vector3(0, 1.7, 0), 0.82, 0.66, 0.4, 12, P.LEARN_ROOF)
	model.prism(OF_THREE + Vector3(0, 2.1, 0), 0.66, 0.3, 0.3, 12, P.LEARN_ROOF)
	model.prism(OF_THREE + Vector3(0, 2.4, 0), 0.3, 0.0, 0.08, 12, P.LEARN_ROOF)
	# The slit and what looks out of it.
	model.box(OF_THREE + Vector3(0, 1.7, 0.6), Vector3(0.26, 0.6, 0.36), P.DARK)
	for step in 5:
		model.prism(OF_THREE + Vector3(0, 1.95 + step * 0.13, 0.62 + step * 0.13), 0.11, 0.11,
				0.16, 6, GOLD)
	for side: float in [-1.0, 1.0]:
		model.prism(OF_THREE + Vector3(side * 0.95, 0.35, 0.45), 0.2, 0.17, 0.9, 6, P.WALL)
		model.prism(OF_THREE + Vector3(side * 0.95, 1.25, 0.45), 0.26, 0.0, 0.35, 6, P.LEARN_ROOF)


# --- Mild land ---

static func _tree(model: LowPoly) -> void:
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		model.prism(way * 0.62, 0.3, 0.0, 0.7, 5, P.TRUNK)
		model.box(way * 1.0, Vector3(0.9, 0.12, 0.16), P.TRUNK, -i * TAU / 6.0)
	model.prism(Vector3.ZERO, 0.62, 0.4, 2.0, 8, P.TRUNK)
	for i in 6:
		var angle := i * TAU / 6.0 + 0.3
		add_leaves(model, Vector3(cos(angle) * 1.0, 1.65 + 0.2 * (i % 2), sin(angle) * 0.9),
				0.85, P.LEAVES.darkened(0.06 * (i % 3)))
	add_leaves(model, Vector3(0, 2.2, 0), 1.25, P.LEAVES.lightened(0.08))
	add_leaves(model, Vector3(0.1, 3.0, 0), 0.8, P.LEAVES.lightened(0.16))


## A rounded part of the crown of a large tree.
static func add_leaves(model: LowPoly, at: Vector3, radius: float, color: Color) -> void:
	model.prism(at, radius * 0.6, radius, radius * 0.4, 7, color.darkened(0.08))
	model.prism(at + Vector3(0, radius * 0.4, 0), radius, radius * 0.55, radius * 0.5, 7, color)
	model.prism(at + Vector3(0, radius * 0.9, 0), radius * 0.55, 0.0, radius * 0.22, 7, color)


# Round fields around standing stones.
static func _meadows(model: LowPoly) -> void:
	for ring in 3:
		var count := 10 + ring * 5
		for i in count:
			if i % (5 if ring == 2 else 10) == 0:
				continue
			var angle := i * TAU / count
			model.box(Vector3(cos(angle), 0, sin(angle)) * (1.05 + ring * 0.42),
					Vector3(0.26, 0.3, 0.42), GOLD.lightened(0.08 * ((i + ring) % 3)), -angle)
	model.prism(Vector3.ZERO, 0.7, 0.66, 0.1, 10, P.STONE)
	for i in 5:
		var angle := i * TAU / 5.0 + 0.3
		model.box(Vector3(cos(angle), 0.1, sin(angle)) * Vector3(0.5, 1, 0.5),
				Vector3(0.16, 0.75, 0.12), P.STONE.lightened(0.1), -angle)
	model.prism(Vector3(0, 0.1, 0), 0.13, 0.09, 1.5, 6, P.WOOD)
	model.prism(Vector3(0, 1.35, 0), 0.1, 0.36, 0.45, 8, P.STRAW)
	model.prism(Vector3(0, 1.8, 0), 0.36, 0.0, 0.3, 8, GOLD)


# --- Hot land ---

static func _oasis(model: LowPoly) -> void:
	model.prism(Vector3.ZERO, 1.6, 1.5, 0.08, 12, MOSS)
	model.prism(Vector3(0, 0.08, 0), 1.0, 1.0, 0.03, 12, WATER.lightened(0.15))
	for i in 9:
		var angle := i * TAU / 9.0
		_add_palm(model, Vector3(cos(angle) * 1.55, 0, sin(angle) * 1.1),
				0.9 + 0.25 * (i % 3))
	# A small temple in the middle of the water.
	model.prism(Vector3(0, 0.08, 0), 0.5, 0.46, 0.14, 8, P.WALL)
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		model.prism(way * 0.34 + Vector3(0, 0.22, 0), 0.05, 0.05, 0.62, 5, P.WALL)
	model.prism(Vector3(0, 0.84, 0), 0.48, 0.3, 0.2, 8, WATER)
	model.prism(Vector3(0, 1.04, 0), 0.3, 0.0, 0.22, 8, GOLD)


static func _add_palm(model: LowPoly, at: Vector3, height: float) -> void:
	model.prism(at, 0.07, 0.05, height, 5, P.TRUNK)
	model.prism(at + Vector3(0, height, 0), 0.4, 0.0, 0.18, 6, P.LEAVES)
	model.prism(at + Vector3(0, height - 0.12, 0), 0.1, 0.36, 0.12, 6, P.LEAVES.darkened(0.1))


# Only the tops of its towers look out of the sand.
static func _buried_city(model: LowPoly) -> void:
	var random := _random()
	model.crag(Vector3(-0.8, 0, -0.5), 1.4, 0.55, SAND, SAND, random, 10)
	model.crag(Vector3(0.9, 0, 0.5), 1.3, 0.4, SAND, SAND, random, 10)
	for tower: Vector3 in [Vector3(-1.0, 1.5, -0.7), Vector3(0.2, 2.2, -0.9),
			Vector3(1.2, 1.3, -0.3), Vector3(-0.5, 0.9, 0.7), Vector3(1.4, 0.8, 0.9)]:
		var at := Vector3(tower.x, 0, tower.z)
		model.box(at, Vector3(0.6, tower.y, 0.6), SANDSTONE, tower.x)
		model.box(at + Vector3(0, tower.y, 0), Vector3(0.74, 0.12, 0.74),
				SANDSTONE.lightened(0.15), tower.x)
	model.prism(Vector3(0.2, 2.32, -0.9), 0.36, 0.22, 0.22, 8, P.LEARN_ROOF)
	model.prism(Vector3(0.2, 2.54, -0.9), 0.22, 0.0, 0.2, 8, GOLD)
	for i in 4:
		model.prism(Vector3(-0.1 + i * 0.4, 0, 1.25 - 0.1 * i), 0.1, 0.09, 0.5 + 0.22 * (i % 3),
				6, SANDSTONE.lightened(0.1))
	model.prism(Vector3(-1.5, 0, 0.6), 0.2, 0.13, 1.4, 4, SANDSTONE.lightened(0.1))
	model.prism(Vector3(-1.5, 1.4, 0.6), 0.13, 0.0, 0.2, 4, GOLD)


# A stepped hill of stone with a round metal door.
static func _vaults(model: LowPoly) -> void:
	for step in 4:
		model.box(OF_THREE + Vector3(0, step * 0.42, -0.1),
				Vector3(2.5 - step * 0.5, 0.42, 1.9 - step * 0.4),
				SANDSTONE.lightened(0.05 * step))
	model.box(OF_THREE + Vector3(0, 0, 0.85), Vector3(1.0, 1.05, 0.35), SANDSTONE.darkened(0.1))
	model.box(OF_THREE + Vector3(0, 0.05, 1.03), Vector3(0.68, 0.86, 0.04), P.METAL)
	model.box(OF_THREE + Vector3(0, 0.4, 1.06), Vector3(0.5, 0.12, 0.03), GOLD)
	for side: float in [-1.0, 1.0]:
		model.prism(OF_THREE + Vector3(side * 0.85, 0, 1.0), 0.17, 0.12, 1.3, 4, SANDSTONE)
		model.prism(OF_THREE + Vector3(side * 0.85, 1.3, 1.0), 0.13, 0.0, 0.25, 4, GOLD)
	model.prism(OF_THREE + Vector3(0, 1.68, -0.1), 0.3, 0.0, 0.4, 4, GOLD, PI / 4.0)


static func _temple(model: LowPoly) -> void:
	for step in 3:
		model.box(Vector3(0, step * 0.13, 0), Vector3(3.5 - step * 0.25, 0.13, 2.4 - step * 0.25),
				P.WALL.darkened(0.08 - step * 0.04))
	model.box(Vector3(0, 0.39, -0.1), Vector3(2.0, 1.15, 1.15), P.WALL)
	model.box(Vector3(0, 0.39, 0.49), Vector3(0.45, 0.85, 0.03), P.DARK)
	for i in 6:
		for z: float in [-0.8, 0.8]:
			model.prism(Vector3((i - 2.5) * 0.52, 0.39, z), 0.11, 0.09, 1.2, 7, P.WALL)
	model.box(Vector3(0, 1.59, 0), Vector3(3.0, 0.2, 1.95), P.WALL.lightened(0.1))
	model.gable(Vector3(0, 1.79, 0), Vector3(3.15, 0.75, 2.15), P.LEARN_ROOF, P.WALL)
	for side: float in [-1.0, 1.0]:
		model.prism(Vector3(side * 1.45, 0.26, 1.15), 0.16, 0.12, 0.45, 6, P.STONE)
		model.prism(Vector3(side * 1.45, 0.71, 1.15), 0.15, 0.0, 0.3, 6, P.FIRE)


# --- By the water ---

static func _sunken_city(model: LowPoly) -> void:
	model.prism(Vector3.ZERO, 2.05, 2.05, 0.05, 14, WATER)
	model.prism(Vector3(0, 0.05, 0), 0.95, 0.9, 0.2, 10, P.STONE)
	for i in 8:
		var way := Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0))
		model.prism(way * 0.78 + Vector3(0, 0.25, 0), 0.09, 0.08, 0.95, 6, P.STONE.lightened(0.12))
	model.prism(Vector3(0, 1.2, 0), 0.95, 0.9, 0.12, 10, P.STONE)
	model.prism(Vector3(0, 1.32, 0), 0.82, 0.55, 0.42, 10, CRYSTAL.darkened(0.2))
	model.prism(Vector3(0, 1.74, 0), 0.55, 0.0, 0.32, 10, CRYSTAL.darkened(0.1))
	for i in 7:
		var angle := i * TAU / 7.0 + 0.2
		var at := Vector3(cos(angle), 0.0, sin(angle)) * (1.45 + 0.2 * (i % 2))
		var height := 0.35 + 0.35 * (i % 3)
		model.box(at, Vector3(0.4, height, 0.36), P.STONE.darkened(0.06), angle)
		model.box(at + Vector3(0, height, 0), Vector3(0.44, 0.05, 0.4), MOSS, angle)


static func _port(model: LowPoly) -> void:
	model.box(Vector3(0, 0, -0.55), Vector3(3.3, 0.18, 1.1), P.STONE)
	for x: float in [-1.15, 0.0, 1.15]:
		model.box(Vector3(x, 0, 0.55), Vector3(0.34, 0.16, 1.3), P.WOOD)
	model.house(Vector3(-0.95, 0.18, -0.6), Vector3(1.0, 0.7, 0.7), P.WALL,
			P.LEARN_ROOF)
	model.house(Vector3(0.25, 0.18, -0.65), Vector3(0.9, 0.55, 0.6), P.WALL,
			P.HOME_ROOF)
	# A crane and what it unloads.
	model.box(Vector3(1.2, 0.18, -0.4), Vector3(0.16, 1.6, 0.16), P.DARK_WOOD)
	model.box(Vector3(1.2, 1.7, 0.05), Vector3(0.12, 0.12, 1.3), P.DARK_WOOD)
	model.box(Vector3(1.2, 0.75, 0.6), Vector3(0.3, 0.26, 0.3), P.STRAW)
	model.box(Vector3(1.2, 1.0, 0.6), Vector3(0.03, 0.72, 0.03), P.DARK)
	for x: float in [-0.58, 0.58]:
		var at := Vector3(x, 0.02, 0.65)
		model.box(at, Vector3(0.36, 0.2, 0.95), P.DARK_WOOD)
		model.box(at + Vector3(0, 0.2, 0), Vector3(0.05, 1.0, 0.05), P.WOOD)
		model.box(at + Vector3(0, 0.45, 0), Vector3(0.62, 0.6, 0.04), P.CLOTH)


# --- Anywhere ---

static func _great_hall(model: LowPoly) -> void:
	model.box(Vector3.ZERO, Vector3(3.6, 0.16, 2.3), P.STONE)
	model.box(Vector3(0, 0.16, 0), Vector3(3.0, 0.85, 1.4), P.WOOD)
	model.gable(Vector3(0, 0.95, 0), Vector3(3.5, 1.45, 2.1), P.HOME_ROOF.darkened(0.1), P.WOOD)
	model.gable(Vector3(0, 0.95, 0.55), Vector3(1.1, 1.0, 1.0), P.HOME_ROOF, P.WALL, PI / 2.0)
	model.box(Vector3(0, 0.16, 0.8), Vector3(0.62, 0.85, 0.3), P.DARK_WOOD)
	model.box(Vector3(0, 0.16, 0.96), Vector3(0.36, 0.62, 0.02), P.FIRE)
	for x: float in [-1.35, -0.95, 0.95, 1.35]:
		model.box(Vector3(x, 0.16, 0.85), Vector3(0.12, 0.95, 0.12), P.DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.62, 0.16, 1.05), Vector3(0.07, 1.7, 0.07), P.DARK_WOOD)
		model.box(Vector3(side * 0.62, 1.05, 1.1), Vector3(0.3, 0.75, 0.03), GOLD)
		# Carved heads where the beams of the roof cross.
		model.prism(Vector3(side * 1.75, 2.3, 0), 0.12, 0.0, 0.5, 4, P.DARK_WOOD)


static func _lost_city(model: LowPoly) -> void:
	for i in 6:
		var angle := i * TAU / 6.0
		var next := angle + TAU / 6.0
		var at := Vector3(cos(angle), 0, sin(angle)) * 1.85
		var middle := (at + Vector3(cos(next), 0, sin(next)) * 1.85) * 0.5
		model.prism(at, 0.3, 0.26, 1.15, 6, P.STONE)
		model.prism(at + Vector3(0, 1.15, 0), 0.36, 0.0, 0.5, 6, P.TRADE_ROOF)
		model.box(middle, Vector3(1.4, 0.6 if i != 1 else 0.16, 0.18), P.STONE.darkened(0.08),
				-(angle + TAU / 12.0) + PI / 2.0)
	for house: Vector3 in [Vector3(-0.9, 0.35, 0.5), Vector3(-0.3, 0.3, 0.95),
			Vector3(0.9, 0.4, 0.45), Vector3(0.45, 0.3, 0.95), Vector3(-1.0, 0.4, -0.4)]:
		model.house(Vector3(house.x, 0, house.z), Vector3(0.44, house.y, 0.36), P.WALL,
				P.HOME_ROOF, house.x * 0.3)
	model.prism(Vector3(0.1, 0, -0.35), 0.75, 0.68, 0.55, 8, P.STONE)
	model.prism(Vector3(0.1, 0.55, -0.35), 0.48, 0.42, 1.0, 8, P.STONE.lightened(0.1))
	model.prism(Vector3(0.1, 1.55, -0.35), 0.28, 0.24, 0.7, 8, P.WALL)
	model.prism(Vector3(0.1, 2.25, -0.35), 0.32, 0.0, 0.7, 8, GOLD)


static func _bazaar(model: LowPoly) -> void:
	var cloths: Array[Color] = [P.HOME_ROOF, GOLD, P.LEARN_ROOF, P.TRADE_ROOF, P.GATHER_ROOF]
	model.prism(Vector3.ZERO, 2.0, 1.95, 0.06, 12, SANDSTONE.lightened(0.1))
	for i in 10:
		var angle := i * TAU / 10.0 + 0.3
		var at := Vector3(cos(angle), 0, sin(angle)) * 1.55
		model.box(at + Vector3(0, 0.06, 0), Vector3(0.4, 0.26, 0.34), P.WOOD, -angle)
		model.prism(at + Vector3(0, 0.55, 0), 0.42, 0.0, 0.36, 4, cloths[i % cloths.size()], -angle)
		model.box(at + Vector3(0, 0.06, 0), Vector3(0.06, 0.52, 0.06), P.DARK_WOOD, -angle)
	model.prism(Vector3(0, 0.06, 0), 0.9, 0.86, 0.75, 8, P.WALL)
	for i in 8:
		var way := Vector3(cos((i + 0.5) * TAU / 8.0), 0, sin((i + 0.5) * TAU / 8.0))
		model.box(way * 0.8 + Vector3(0, 0.06, 0), Vector3(0.06, 0.5, 0.3), P.DARK,
				-(i + 0.5) * TAU / 8.0)
	model.prism(Vector3(0, 0.81, 0), 0.95, 0.95, 0.1, 8, GOLD)
	model.prism(Vector3(0, 0.91, 0), 0.8, 0.85, 0.35, 10, P.TRADE_ROOF)
	model.prism(Vector3(0, 1.26, 0), 0.85, 0.45, 0.5, 10, P.TRADE_ROOF)
	model.prism(Vector3(0, 1.76, 0), 0.45, 0.0, 0.5, 10, P.TRADE_ROOF.lightened(0.1))
	model.prism(Vector3(0, 2.2, 0), 0.07, 0.0, 0.5, 6, GOLD)


static func _grotto(model: LowPoly) -> void:
	var random := _random()
	model.crag(OF_THREE + Vector3(0, 0, -0.35), 1.25, 1.9, MOSS.darkened(0.15), MOSS, random, 9)
	model.crag(OF_THREE + Vector3(-0.85, 0, 0.35), 0.6, 1.0, P.DARK_STONE, MOSS, random, 7)
	model.crag(OF_THREE + Vector3(0.85, 0, 0.35), 0.6, 1.2, P.DARK_STONE, MOSS, random, 7)
	model.prism(OF_THREE + Vector3(0, 0, 0.55), 0.5, 0.32, 0.85, 7, P.DARK)
	for crystal: Vector3 in [Vector3(-0.32, 0.55, 0.95), Vector3(-0.12, 0.8, 1.05),
			Vector3(0.14, 0.45, 1.1), Vector3(0.36, 0.7, 0.95)]:
		model.prism(OF_THREE + Vector3(crystal.x, 0, crystal.z), 0.1, 0.0, crystal.y, 5, CRYSTAL)
	model.prism(OF_THREE + Vector3(0, 0, 1.15), 0.42, 0.42, 0.03, 9, WATER)


# The same rocks every time the game starts.
static func _random() -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	return random
