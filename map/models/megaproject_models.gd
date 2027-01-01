class_name MegaprojectModels
## Placeholder shapes for what stands on the map of the world, built in code. One hex
## there is a whole region; the region the player picked is at (0, 0, 0). Give a
## megaproject its own [member DataDef.map_model] to replace the one here.

const P := preload("res://map/models/map_palette.gd")
const GOLD := Color("dcb24a")
const BLOSSOM := Color("f3d9a4")
const LAVA := Color("e0622f")
const WATER := Color("6fb1cc")
const LIGHT := Color("bfe3ff")
const PORTAL := Color("9a7be0")
## From the middle of a region to the middle of the next one in its row.
const STEP := ProjectModels.HEX_STEP


static func has(id: StringName) -> bool:
	return _get_all().has(id)


static func build(id: StringName) -> ArrayMesh:
	var model := LowPoly.new()
	_get_all()[id].call(model)
	return model.build()


static func _get_all() -> Dictionary[StringName, Callable]:
	return {
		&"world_tree": _world_tree, &"deep_forge": _deep_forge, &"grand_canal": _grand_canal,
		&"sky_tower": _sky_tower, &"capital": _capital, &"second_gate": _second_gate,
	}


# Higher than any mountain, with roots that reach into every region around it.
static func _world_tree(model: LowPoly) -> void:
	for i in 6:
		var angle := i * TAU / 6.0
		var way := Vector3(cos(angle), 0, sin(angle))
		model.prism(way * 0.6, 0.38, 0.0, 1.3, 6, P.TRUNK.darkened(0.08))
		model.box(way * 1.25, Vector3(1.5, 0.2, 0.26), P.TRUNK.darkened(0.08), -angle)
		model.box(way * 1.95, Vector3(0.7, 0.1, 0.16), P.TRUNK.darkened(0.08), -angle)
	model.prism(Vector3.ZERO, 0.7, 0.42, 3.2, 9, P.TRUNK)
	# Rings that hold the old trunk together, and a stair around it.
	for ring in 3:
		model.prism(Vector3(0, 0.9 + ring * 0.6, 0), 0.66 - ring * 0.055, 0.64 - ring * 0.055,
				0.08, 9, GOLD)
	for step in 14:
		var angle := step * 0.55
		model.box(Vector3(cos(angle) * 0.68, 0.3 + step * 0.16, sin(angle) * 0.68),
				Vector3(0.3, 0.06, 0.2), P.WALL, -angle)
	for i in 7:
		var angle := i * TAU / 7.0
		WonderModels.add_leaves(model, Vector3(cos(angle) * 1.35, 2.3 + 0.3 * (i % 2),
				sin(angle) * 1.2), 1.05, P.LEAVES.darkened(0.05 * (i % 3)))
	for i in 5:
		var angle := i * TAU / 5.0 + 0.4
		WonderModels.add_leaves(model, Vector3(cos(angle) * 0.8, 3.3, sin(angle) * 0.75),
				0.95, P.LEAVES.lightened(0.07))
	WonderModels.add_leaves(model, Vector3(0, 4.0, 0), 1.0, P.LEAVES.lightened(0.15))
	for i in 9:
		var angle := i * TAU / 9.0 + 0.2
		model.prism(Vector3(cos(angle) * 1.75, 2.75 + 0.25 * (i % 3), sin(angle) * 1.55),
				0.12, 0.0, 0.3, 5, BLOSSOM)


# A hole in the ground that is always lit from below, with chimneys all around.
static func _deep_forge(model: LowPoly) -> void:
	model.prism(Vector3.ZERO, 2.15, 1.75, 0.5, 12, P.DARK_STONE)
	model.prism(Vector3(0, 0.5, 0), 1.75, 1.6, 0.25, 12, P.STONE)
	model.prism(Vector3(0, 0.75, 0), 1.15, 1.15, 0.05, 12, LAVA)
	for i in 12:
		var angle := (i + 0.5) * TAU / 12.0
		model.box(Vector3(cos(angle) * 1.2, 0.75, sin(angle) * 1.2), Vector3(0.14, 0.22, 0.62),
				P.DARK_STONE, -angle)
	for i in 6:
		var angle := i * TAU / 6.0 + TAU / 12.0
		var at := Vector3(cos(angle) * 1.5, 0.6, sin(angle) * 1.45)
		var height := 1.9 + 0.5 * (i % 2)
		model.prism(at, 0.27, 0.17, height, 8, P.CRAFT_ROOF)
		model.prism(at + Vector3(0, height, 0), 0.22, 0.2, 0.12, 8, P.METAL, 0.0, LAVA)
	# A hammer as large as a house over the fire.
	for x: float in [-0.72, 0.72]:
		model.box(Vector3(x, 0.75, 0), Vector3(0.2, 2.1, 0.3), P.METAL)
	model.box(Vector3(0, 2.75, 0), Vector3(1.8, 0.26, 0.36), P.METAL)
	model.box(Vector3(0, 1.75, 0), Vector3(0.16, 1.05, 0.16), P.STONE)
	model.box(Vector3(0, 1.3, 0), Vector3(0.66, 0.5, 0.5), P.DARK_STONE)


# Locks over four regions in a row, with ships between them.
static func _grand_canal(model: LowPoly) -> void:
	var middle := Vector3(STEP * 1.5, 0, 0)
	var length := STEP * 3.0 + 1.5
	model.box(middle, Vector3(length, 0.16, 1.15), P.STONE)
	model.box(middle + Vector3(0, 0.16, 0), Vector3(length, 0.03, 0.62), WATER)
	for z: float in [-0.44, 0.44]:
		model.box(middle + Vector3(0, 0.16, z), Vector3(length, 0.2, 0.2),
				P.STONE.lightened(0.12))
	for i in 4:
		var at := Vector3(STEP * i, 0.16, 0)
		for z: float in [-0.5, 0.5]:
			model.box(at + Vector3(0, 0, z), Vector3(0.36, 1.25, 0.34), P.WALL)
			model.prism(at + Vector3(0, 1.25, z), 0.3, 0.0, 0.42, 4, P.LEARN_ROOF, PI / 4.0)
		model.box(at + Vector3(0, 0, 0), Vector3(0.1, 0.55, 0.66), P.DARK_WOOD)
		model.box(at + Vector3(0, 1.0, 0), Vector3(0.24, 0.16, 0.7), P.WALL)
	for i in 3:
		var at := Vector3(STEP * (i + 0.5), 0.17, 0.06 - 0.12 * (i % 2))
		model.box(at, Vector3(0.66, 0.16, 0.26), P.DARK_WOOD)
		model.box(at + Vector3(0, 0.16, 0), Vector3(0.05, 0.85, 0.05), P.WOOD)
		model.box(at + Vector3(0.05, 0.36, 0), Vector3(0.04, 0.5, 0.5), P.CLOTH)


# So high that clouds would hang around its middle.
static func _sky_tower(model: LowPoly) -> void:
	var at := ProjectModels.MIDDLE_OF_THREE
	model.prism(at, 1.15, 1.05, 0.25, 12, P.STONE)
	for i in 6:
		var angle := i * TAU / 6.0
		var way := Vector3(cos(angle), 0, sin(angle))
		model.box(at + way * 0.72 + Vector3(0, 0.25, 0), Vector3(0.5, 1.1, 0.16), P.WALL, -angle)
	for level in 5:
		var width := 0.62 - level * 0.085
		model.prism(at + Vector3(0, 0.25 + level * 0.95, 0), width, width * 0.86, 0.87, 10,
				P.WALL.darkened(0.03 * (level % 2)))
		model.prism(at + Vector3(0, 1.12 + level * 0.95, 0), width + 0.05, width + 0.05, 0.08,
				10, GOLD if level == 4 else P.LEARN_ROOF)
	for i in 5:
		var angle := i * TAU / 5.0
		model.box(at + Vector3(cos(angle) * 0.22, 5.0, sin(angle) * 0.22),
				Vector3(0.06, 0.5, 0.06), GOLD)
	model.prism(at + Vector3(0, 5.1, 0), 0.0, 0.2, 0.2, 8, LIGHT)
	model.prism(at + Vector3(0, 5.3, 0), 0.2, 0.0, 0.2, 8, LIGHT)
	model.prism(at + Vector3(0, 5.5, 0), 0.05, 0.0, 0.6, 5, GOLD)


# Three rings of walls that rise towards a palace.
static func _capital(model: LowPoly) -> void:
	var radii: Array[float] = [2.1, 1.5, 0.95]
	for ring in radii.size():
		var base := ring * 0.3
		model.prism(Vector3(0, base, 0), radii[ring], radii[ring] - 0.05, 0.3, 12,
				P.STONE.lightened(0.05 * ring))
		for i in 12:
			var angle := (i + 0.5) * TAU / 12.0
			var way := Vector3(cos(angle), 0, sin(angle))
			model.box(way * (radii[ring] - 0.08) + Vector3(0, base + 0.3, 0),
					Vector3(0.1, 0.2, radii[ring] * 0.5), P.WALL, -angle)
			if i % 2 == ring % 2:
				var corner := Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) \
						* (radii[ring] - 0.08)
				model.prism(corner + Vector3(0, base + 0.3, 0), 0.13, 0.11, 0.5, 6, P.WALL)
				model.prism(corner + Vector3(0, base + 0.8, 0), 0.17, 0.0, 0.3, 6, P.HOME_ROOF)
	for i in 16:
		var angle := i * TAU / 16.0 + 0.1
		model.house(Vector3(cos(angle) * 1.78, 0.3, sin(angle) * 1.78),
				Vector3(0.3, 0.24 + 0.05 * (i % 3), 0.22), P.WALL,
				[P.HOME_ROOF, P.LEARN_ROOF, P.TRADE_ROOF][i % 3], -angle)
	for i in 9:
		var angle := i * TAU / 9.0
		model.house(Vector3(cos(angle) * 1.2, 0.6, sin(angle) * 1.2),
				Vector3(0.3, 0.32, 0.24), P.WALL, P.HOME_ROOF, -angle)
	model.prism(Vector3(0, 0.9, 0), 0.62, 0.58, 0.8, 8, P.WALL)
	model.prism(Vector3(0, 1.7, 0), 0.66, 0.66, 0.08, 8, GOLD)
	model.prism(Vector3(0, 1.78, 0), 0.5, 0.34, 0.45, 8, P.LEARN_ROOF)
	model.prism(Vector3(0, 2.23, 0), 0.34, 0.0, 0.5, 8, GOLD)
	for i in 4:
		var angle := i * TAU / 4.0 + PI / 4.0
		var at := Vector3(cos(angle) * 0.66, 0.9, sin(angle) * 0.66)
		model.prism(at, 0.16, 0.13, 1.35, 7, P.WALL)
		model.prism(at + Vector3(0, 1.35, 0), 0.2, 0.0, 0.5, 7, GOLD)


# The gate at home, but for a whole world.
static func _second_gate(model: LowPoly) -> void:
	var middle := Vector3(STEP, 0, 0)
	for step in 3:
		model.box(middle + Vector3(0, step * 0.12, 0), Vector3(5.0 - step * 0.3, 0.12,
				1.5 - step * 0.2), P.STONE.lightened(0.06 * step))
	for side: float in [-1.0, 1.0]:
		var at := middle + Vector3(side * 1.55, 0.36, 0)
		model.box(at, Vector3(0.95, 3.2, 0.85), P.DARK_STONE)
		model.box(at + Vector3(0, 3.2, 0), Vector3(1.1, 0.16, 1.0), GOLD)
		model.prism(at + Vector3(0, 3.36, 0), 0.62, 0.0, 1.2, 4, P.DARK_STONE, PI / 4.0)
		for level in 3:
			model.box(at + Vector3(0, 0.5 + level * 0.9, 0.44), Vector3(0.34, 0.5, 0.04), PORTAL)
	# The arch, out of blocks.
	for i in 9:
		var angle := PI * (i + 0.5) / 9.0
		model.box(middle + Vector3(cos(angle) * 1.12, 2.35 + sin(angle) * 1.12, 0),
				Vector3(0.36, 0.36, 0.7), P.STONE if i % 2 == 0 else GOLD)
	model.box(middle + Vector3(0, 0.36, 0), Vector3(2.16, 2.15, 0.06), PORTAL)
	model.box(middle + Vector3(0, 2.5, 0), Vector3(1.75, 0.5, 0.06), PORTAL.lightened(0.15))
	model.box(middle + Vector3(0, 3.0, 0), Vector3(1.1, 0.4, 0.06), PORTAL.lightened(0.3))
