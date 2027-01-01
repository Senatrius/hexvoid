class_name PlaceModels
## Placeholder shapes for what can be found on the map, and for those who walk on
## it. A file in [ModelFiles] replaces the one here.

## Where models that replace these shapes are, see [ModelNames].
const FOLDER := "places"
const P := preload("res://map/models/map_palette.gd")
## A few large trees, for landmarks with something else to see between them.
const TREE_SPOTS: Array[Vector2] = [
	Vector2(-0.42, -0.3), Vector2(0.38, -0.38), Vector2(-0.02, 0.06), Vector2(-0.4, 0.4),
	Vector2(0.42, 0.32),
]


static func ruins() -> ArrayMesh:
	var model := LowPoly.new()
	model.prism(Vector3.ZERO, 0.66, 0.62, 0.04, 8, P.STONE.darkened(0.1))
	var heights: Array[float] = [0.55, 0.2, 0.42, 0.14, 0.34]
	for i in heights.size():
		var angle := TAU * i / heights.size()
		model.prism(Vector3(cos(angle) * 0.46, 0.04, sin(angle) * 0.42), 0.09, 0.085, heights[i], 7,
				P.STONE.lightened(0.25))
	return model.build()


static func cave() -> ArrayMesh:
	var model := LowPoly.new()
	model.box(Vector3(0, 0, 0.56), Vector3(0.34, 0.3, 0.14), P.DARK)
	return model.build()


## Lumps of what an explored cave holds, in its colour.
static func ore() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var model := LowPoly.new()
	for spot: Vector2 in [Vector2(-0.34, 0.66), Vector2(0.32, 0.7), Vector2(0.05, 0.78)]:
		model.crag(Vector3(spot.x, 0, spot.y), 0.11, 0.15, Color.WHITE, Color.WHITE, random, 5)
	return model.build()


static func landmark(definition: LandmarkDef) -> ArrayMesh:
	var model := LowPoly.new()
	var color := definition.map_color
	match definition.id:
		&"hot_spring", &"oasis":
			model.prism(Vector3.ZERO, 0.6, 0.5, 0.1, 9, P.STONE)
			model.prism(Vector3(0, 0.06, 0), 0.44, 0.44, 0.045, 9, Color("7fc0cc"))
		&"great_oak", &"ancient_grove":
			model.prism(Vector3.ZERO, 0.17, 0.11, 0.5, 6, P.TRUNK)
			model.prism(Vector3(0, 0.45, 0), 0.32, 0.62, 0.28, 8, P.LEAVES.darkened(0.12))
			model.prism(Vector3(0, 0.73, 0), 0.62, 0.42, 0.32, 8, P.LEAVES)
			model.prism(Vector3(0, 1.05, 0), 0.42, 0.0, 0.18, 8, P.LEAVES.lightened(0.1))
		&"wild_orchard":
			for spot: Vector2 in TREE_SPOTS:
				var at := Vector3(spot.x, 0, spot.y)
				model.prism(at, 0.04, 0.03, 0.2, 5, P.TRUNK)
				model.prism(at + Vector3(0, 0.18, 0), 0.2, 0.16, 0.2, 6, P.LEAVES.lightened(0.1))
				model.box(at + Vector3(0.05, 0.36, 0.06), Vector3(0.08, 0.08, 0.08), color)
		&"petrified_forest":
			for spot: Vector2 in TREE_SPOTS:
				model.prism(Vector3(spot.x, 0, spot.y), 0.08, 0.05, 0.4 + 0.3 * absf(spot.x), 5,
						P.DARK_STONE)
		&"standing_stones":
			for i in 5:
				var angle := TAU * i / 5.0
				model.box(Vector3(cos(angle) * 0.45, 0, sin(angle) * 0.4), Vector3(0.18, 0.6, 0.12),
						P.STONE, -angle)
		&"watchtower_ruin":
			model.prism(Vector3.ZERO, 0.3, 0.25, 0.65, 7, P.STONE)
			model.box(Vector3(0.45, 0, 0.3), Vector3(0.22, 0.16, 0.2), P.STONE, 0.5)
		&"clover_meadow":
			for i in 14:
				var angle := i * 2.4
				model.prism(Vector3(cos(angle), 0, sin(angle)) * (0.12 + 0.045 * i), 0.07, 0.0, 0.1, 5,
						color if i % 3 > 0 else P.CLOTH)
		_:
			var random := RandomNumberGenerator.new()
			random.seed = hash(definition.id)
			for spot: Vector2 in [Vector2(-0.3, -0.1), Vector2(0.3, 0.05), Vector2(0, 0.35)]:
				model.crag(Vector3(spot.x, 0, spot.y), 0.24, random.randf_range(0.3, 0.6),
						color.lerp(P.STONE, 0.3), color, random, 5)
	return model.build()


## Somebody on foot. The clothes take the colour they get on the map.
## Small, which makes everything else look large.
static func person() -> ArrayMesh:
	return LowPoly.new().prism(Vector3.ZERO, 0.055, 0.03, 0.12, 6, Color.WHITE) \
			.prism(Vector3(0, 0.12, 0), 0.034, 0.028, 0.055, 6, Color("d9b698")).build()


static func star_piece() -> ArrayMesh:
	return LowPoly.new().prism(Vector3(0, 0.06, 0), 0.0001, 0.2, 0.16, 6, Color.WHITE) \
			.prism(Vector3(0, 0.22, 0), 0.2, 0.0, 0.2, 6, Color.WHITE).build(
					preload("res://map/models/marker_material.tres"))
