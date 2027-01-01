class_name MegaprojectModels
## Placeholder shapes for what stands on the map of the world, built in code. One hex
## there is a whole region; the region the player picked is at (0, 0, 0). Give a
## megaproject its own [member DataDef.map_model] to replace the one here.

const P := preload("res://map/models/map_palette.gd")
const GOLD := Color("dcb24a")
const BLOSSOM := Color("f3d9a4")


static func has(id: StringName) -> bool:
	return id == &"world_tree"


static func build(id: StringName) -> ArrayMesh:
	var model := LowPoly.new()
	match id:
		&"world_tree":
			_world_tree(model)
	return model.build()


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
