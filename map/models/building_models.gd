class_name BuildingModels
## Placeholder shapes for buildings and great projects, built in code. A file in
## [ModelFiles] replaces the one here.

## Where models that replace these shapes are, see [ModelNames].
const FOLDER := "buildings"
const P := preload("res://map/models/map_palette.gd")
## The last size of a building that grows in place, counted from 0.
const LARGEST := 3


## The shape for a building, or a plain house in its colour if it has none yet.
## [param size] is for those that grow in place.
static func build(definition: DataDef, size := 0) -> ArrayMesh:
	var model := LowPoly.new()
	if YardModels.has(definition.id):
		model.place = YardModels.BUILDING
	match definition.id:
		&"center", &"camp", &"camp_tools", &"camp_fire", &"camp_shelters":
			_camp(model, definition.id)
		&"hut":
			for at: Vector3 in [Vector3(-0.36, 0, -0.18), Vector3(0.32, 0, 0.2)]:
				model.prism(at, 0.23, 0.23, 0.26, 8, P.WALL)
				model.prism(at + Vector3(0, 0.25, 0), 0.33, 0.0, 0.3, 8, P.STRAW)
		&"house":
			model.house(Vector3(-0.32, 0, -0.22), Vector3(0.55, 0.36, 0.42), P.WALL, P.HOME_ROOF, 0.25)
			model.house(Vector3(0.3, 0, 0.24), Vector3(0.5, 0.34, 0.4), P.WALL, P.HOME_ROOF, -0.4)
		&"manor":
			model.house(Vector3(0, 0, -0.15), Vector3(0.95, 0.5, 0.5), P.WALL, P.HOME_ROOF)
			for x: float in [-0.45, 0.45]:
				model.house(Vector3(x, 0, 0.15), Vector3(0.34, 0.42, 0.55), P.WALL, P.HOME_ROOF, PI / 2)
		&"residence":
			model.house(Vector3(0, 0, -0.12), Vector3(0.8, 0.78, 0.5), P.WALL, P.HOME_ROOF)
			for x: float in [-0.46, 0.46]:
				model.prism(Vector3(x, 0, 0.0), 0.17, 0.16, 0.85, 8, P.WALL)
				model.prism(Vector3(x, 0.85, 0.0), 0.21, 0.0, 0.3, 8, P.HOME_ROOF)
			model.box(Vector3(0, 0, 0.3), Vector3(0.4, 0.05, 0.3), P.STONE)
		&"inn":
			model.house(Vector3(-0.1, 0, -0.1), Vector3(0.85, 0.55, 0.5), P.WALL, P.TRADE_ROOF, 0.15)
			_chimney(model, Vector3(0.25, 0, -0.2), 0.95)
			model.box(Vector3(0.5, 0, 0.35), Vector3(0.05, 0.45, 0.05), P.DARK_WOOD)
			model.box(Vector3(0.58, 0.3, 0.35), Vector3(0.2, 0.13, 0.03), P.STRAW)
		&"farmstead", &"estate":
			_farm(model, definition.id == &"estate")
		&"lumber_yard", &"foresters_lodge":
			model.house(Vector3(-0.28, 0, -0.2), Vector3(0.52, 0.34, 0.45), P.WOOD, P.GATHER_ROOF, 0.2)
			_logs(model, Vector3(0.34, 0, 0.24))
			if definition.id == &"foresters_lodge":
				_logs(model, Vector3(0.38, 0, -0.32))
				_chimney(model, Vector3(-0.12, 0, -0.28), 0.7)
		&"hunting_cabin", &"ranch", &"stables":
			model.gable(Vector3(-0.15, 0, -0.1), Vector3(0.7, 0.6, 0.6), P.GATHER_ROOF, P.WOOD, 0.5)
			if definition.id != &"hunting_cabin":
				_fence(model)
			if definition.id == &"stables":
				model.house(Vector3(0.36, 0, -0.34), Vector3(0.44, 0.26, 0.26), P.WOOD,
						P.CRAFT_ROOF, 0.5)
		&"fishing_hut":
			model.house(Vector3(-0.1, 0, -0.1), Vector3(0.5, 0.32, 0.42), P.WOOD, P.GATHER_ROOF, 0.3)
			model.box(Vector3(0.25, 0, 0.5), Vector3(0.2, 0.04, 0.6), P.WOOD, 0.3)
		&"quarry", &"great_quarry", &"sand_pit":
			_pit(model, definition.id)
		&"mines", &"deep_mine":
			_mine(model, definition.id == &"deep_mine")
		&"sawmill", &"timber_yard":
			model.house(Vector3(-0.1, 0, -0.2), Vector3(0.8, 0.32, 0.45), P.WOOD, P.CRAFT_ROOF, 0.1)
			_logs(model, Vector3(0.28, 0, 0.38))
			if definition.id == &"timber_yard":
				_logs(model, Vector3(-0.38, 0, 0.4))
		&"mill", &"windmill":
			_mill(model, 1.0 if definition.id == &"mill" else 1.35)
		&"library", &"university":
			_temple(model, definition.id == &"university")
		&"academy":
			_academy(model)
		&"storehouse":
			_storehouse(model, size)
		&"market":
			_market(model)
		&"seed_house", &"nursery":
			model.house(Vector3(-0.2, 0, -0.15), Vector3(0.6, 0.34, 0.45), P.WALL, P.CRAFT_ROOF, 0.2)
			model.gable(Vector3(0.35, 0, 0.28), Vector3(0.5, 0.26, 0.34), P.GLASS, P.GLASS, 0.2)
			if definition.id == &"nursery":
				model.gable(Vector3(-0.32, 0, 0.42), Vector3(0.5, 0.26, 0.34), P.GLASS, P.GLASS, 0.2)
		&"watchtower", &"lighthouse":
			_tower(model, definition.id == &"lighthouse")
		&"furnace_vent":
			_vent(model)
		&"star_circle":
			for i in 7:
				var angle := TAU * i / 7.0
				model.box(Vector3(cos(angle) * 0.55, 0, sin(angle) * 0.5), Vector3(0.14, 0.45, 0.1),
						P.STONE, -angle)
			model.prism(Vector3.ZERO, 0.18, 0.16, 0.08, 6, P.DARK_STONE)
		&"observatory":
			model.prism(Vector3.ZERO, 0.42, 0.4, 0.4, 10, P.WALL)
			model.prism(Vector3(0, 0.4, 0), 0.42, 0.3, 0.2, 10, P.LEARN_ROOF)
			model.prism(Vector3(0, 0.6, 0), 0.3, 0.0, 0.12, 10, P.LEARN_ROOF)
			model.box(Vector3(0.1, 0.52, 0.2), Vector3(0.12, 0.12, 0.5), P.METAL, 0.4)
		_:
			_workshop(model, definition)
	return model.build()


## One hex of a great project, as tall as it is done.
static func project_block() -> ArrayMesh:
	return LowPoly.new() \
			.prism(Vector3.ZERO, 0.99, 0.96, 0.5, 6, Color.WHITE, LandModels.HEX_TURN) \
			.prism(Vector3(0, 0.5, 0), 0.75, 0.7, 0.3, 6, Color(0.92, 0.92, 0.92), LandModels.HEX_TURN) \
			.prism(Vector3(0, 0.8, 0), 0.45, 0.0, 0.35, 6, Color(0.85, 0.85, 0.85), LandModels.HEX_TURN) \
			.build()


# One hall at first, then halls beside it, and at last a tall one in the middle.
static func _storehouse(model: LowPoly, size: int) -> void:
	var wall := P.WOOD.lightened(0.25)
	if size == 0:
		model.house(Vector3.ZERO, Vector3(1.0, 0.4, 0.62), wall, P.STORE_ROOF)
		return
	model.house(Vector3(0, 0, -0.22), Vector3(1.15, 0.8 if size == LARGEST else 0.5, 0.55),
			P.STONE.lightened(0.15) if size == LARGEST else wall, P.STORE_ROOF)
	for x: float in ([-0.42] if size == 1 else [-0.42, 0.42]):
		model.house(Vector3(x, 0, 0.26), Vector3(0.62, 0.36, 0.42), wall, P.STORE_ROOF, PI / 2)



static func _camp(model: LowPoly, id: StringName) -> void:
	var tents := 4 if id == &"camp_shelters" else 2
	for i in tents:
		var angle := 0.6 + TAU * i / tents
		model.gable(Vector3(cos(angle) * 0.5, 0, sin(angle) * 0.46), Vector3(0.48, 0.4, 0.44),
				P.CLOTH, P.CLOTH.darkened(0.25), angle)
	if id != &"camp" and id != &"center":
		model.prism(Vector3(0.42, 0, 0.42), 0.09, 0.08, 0.1, 6, P.WOOD)
		model.box(Vector3(0.42, 0.1, 0.42), Vector3(0.05, 0.14, 0.05), P.METAL)
	model.prism(Vector3.ZERO, 0.14, 0.11, 0.05, 6, P.DARK_STONE)
	if id == &"camp_fire" or id == &"camp_shelters":
		model.prism(Vector3(0, 0.04, 0), 0.09, 0.0, 0.24, 5, P.FIRE)


static func _farm(model: LowPoly, is_estate: bool) -> void:
	model.house(Vector3(-0.12, 0, -0.1), Vector3(0.62, 0.42, 0.74), P.FARM_WALL, P.METAL, 0.35)
	for x: float in ([0.42, 0.62] if is_estate else [0.48]):
		model.prism(Vector3(x, 0, 0.25), 0.14, 0.14, 0.55, 8, P.WALL)
		model.prism(Vector3(x, 0.55, 0.25), 0.16, 0.0, 0.14, 8, P.METAL)
	if is_estate:
		model.house(Vector3(-0.42, 0, 0.42), Vector3(0.36, 0.26, 0.3), P.WALL, P.FARM_WALL, 0.35)


static func _workshop(model: LowPoly, definition: DataDef) -> void:
	var building := definition as BuildingDef
	var is_better := building != null and building.tier > 1
	model.house(Vector3(-0.05, 0, 0), Vector3(0.75, 0.36, 0.55), P.WALL.darkened(0.12),
			definition.map_color.lerp(P.CRAFT_ROOF, 0.55), -0.15)
	_chimney(model, Vector3(0.26, 0, -0.18), 0.85)
	if is_better:
		_chimney(model, Vector3(-0.1, 0, -0.22), 0.95)
		model.house(Vector3(0.42, 0, 0.38), Vector3(0.34, 0.24, 0.3), P.WALL.darkened(0.12),
				P.CRAFT_ROOF, -0.15)
	if building != null and building.tier > 2:
		model.house(Vector3(-0.42, 0, 0.32), Vector3(0.4, 0.3, 0.34), P.WALL.darkened(0.12),
				P.CRAFT_ROOF, -0.15)
		model.prism(Vector3(-0.42, 0, -0.3), 0.12, 0.08, 1.25, 8, P.DARK_STONE)


static func _pit(model: LowPoly, id: StringName) -> void:
	var stone := P.STRAW.lightened(0.2) if id == &"sand_pit" else P.STONE
	model.prism(Vector3.ZERO, 0.62, 0.58, 0.03, 6, stone.darkened(0.25))
	model.box(Vector3(-0.22, 0, -0.15), Vector3(0.36, 0.25, 0.3), stone, 0.4)
	model.box(Vector3(0.24, 0, 0.1), Vector3(0.26, 0.18, 0.25), stone.lightened(0.1), 0.9)
	model.box(Vector3(-0.08, 0, 0.36), Vector3(0.2, 0.14, 0.2), stone, 0.1)
	# A crane, twice as tall with the better one.
	var height := 0.9 if id == &"great_quarry" else 0.6
	model.box(Vector3(0.35, 0, -0.35), Vector3(0.07, height, 0.07), P.DARK_WOOD)
	model.box(Vector3(0.18, height, -0.35), Vector3(0.45, 0.06, 0.06), P.DARK_WOOD)


# At the foot of the mountain that is there anyway.
static func _mine(model: LowPoly, is_deep: bool) -> void:
	cave_mouth(model)
	model.box(Vector3(0, 0, 0.72), Vector3(0.05, 0.02, 0.3), P.METAL)
	model.box(Vector3(0.02, 0.03, 0.78), Vector3(0.17, 0.11, 0.13), P.DARK_WOOD)
	if is_deep:
		model.box(Vector3(0.42, 0, 0.6), Vector3(0.24, 0.55, 0.2), P.WOOD)
		model.gable(Vector3(0.42, 0.55, 0.6), Vector3(0.32, 0.16, 0.28), P.GATHER_ROOF, P.WOOD)


static func cave_mouth(model: LowPoly) -> void:
	model.box(Vector3(0, 0, 0.56), Vector3(0.3, 0.3, 0.14), P.DARK)
	for x: float in [-0.18, 0.18]:
		model.box(Vector3(x, 0, 0.61), Vector3(0.06, 0.34, 0.07), P.WOOD)
	model.box(Vector3(0, 0.33, 0.61), Vector3(0.46, 0.06, 0.09), P.WOOD)


static func _mill(model: LowPoly, size: float) -> void:
	model.prism(Vector3.ZERO, 0.3, 0.2, 0.7 * size, 8, P.WALL)
	model.prism(Vector3(0, 0.7 * size, 0), 0.26, 0.0, 0.25, 8, P.CRAFT_ROOF)
	for turn: float in [0.0, PI / 2]:
		var is_flat := turn > 0.0
		var length := 0.95 * size
		model.box(Vector3(0, 0.66 * size - (0.03 if is_flat else length * 0.5), 0.27),
				Vector3(length, 0.07, 0.03) if is_flat else Vector3(0.07, length, 0.03), P.WOOD)


static func _temple(model: LowPoly, is_university: bool) -> void:
	model.box(Vector3.ZERO, Vector3(1.05, 0.08, 0.75), P.STONE)
	model.box(Vector3(0, 0.08, -0.05), Vector3(0.8, 0.4, 0.45), P.WALL)
	for i in 4:
		model.box(Vector3(-0.36 + 0.24 * i, 0.08, 0.26), Vector3(0.07, 0.4, 0.07), P.WALL.lightened(0.3))
	model.gable(Vector3(0, 0.48, 0), Vector3(1.0, 0.25, 0.75), P.LEARN_ROOF, P.WALL)
	if is_university:
		model.box(Vector3(0, 0.5, -0.1), Vector3(0.26, 0.45, 0.26), P.WALL)
		model.prism(Vector3(0, 0.95, -0.1), 0.24, 0.0, 0.25, 4, P.LEARN_ROOF, PI / 4)


# Wings on both sides of a round hall with columns and a dome.
static func _academy(model: LowPoly) -> void:
	model.box(Vector3.ZERO, Vector3(1.25, 0.08, 0.85), P.STONE)
	for x: float in [-0.42, 0.42]:
		model.house(Vector3(x, 0.08, -0.05), Vector3(0.36, 0.36, 0.6), P.WALL, P.LEARN_ROOF, PI / 2)
	model.prism(Vector3(0, 0.08, 0), 0.24, 0.24, 0.6, 10, P.WALL)
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		model.box(way * 0.32 + Vector3(0, 0.08, 0), Vector3(0.06, 0.55, 0.06), Color.WHITE)
	model.prism(Vector3(0, 0.63, 0), 0.38, 0.38, 0.06, 10, Color.WHITE)
	model.prism(Vector3(0, 0.69, 0), 0.34, 0.24, 0.16, 10, P.LEARN_ROOF)
	model.prism(Vector3(0, 0.85, 0), 0.24, 0.0, 0.12, 10, P.LEARN_ROOF)


static func _market(model: LowPoly) -> void:
	var cloths: Array[Color] = [P.TRADE_ROOF, P.STRAW, P.HOME_ROOF]
	for i in cloths.size():
		var at := Vector3(cos(i * 2.1) * 0.42, 0, sin(i * 2.1) * 0.38)
		model.box(at, Vector3(0.36, 0.18, 0.26), P.WOOD, i)
		model.gable(at + Vector3(0, 0.3, 0), Vector3(0.46, 0.16, 0.4), cloths[i], cloths[i], i)


static func _tower(model: LowPoly, is_lighthouse: bool) -> void:
	var height := 1.25 if is_lighthouse else 0.9
	model.prism(Vector3.ZERO, 0.25, 0.17, height, 8, P.WALL if is_lighthouse else P.STONE)
	model.prism(Vector3(0, height, 0), 0.25, 0.25, 0.05, 8, P.DARK_WOOD)
	model.prism(Vector3(0, height + 0.05, 0), 0.14, 0.14, 0.14, 8,
			P.FIRE.lightened(0.4) if is_lighthouse else P.WOOD)
	model.prism(Vector3(0, height + 0.19, 0), 0.26, 0.0, 0.22, 8, P.GATHER_ROOF)


static func _vent(model: LowPoly) -> void:
	model.prism(Vector3.ZERO, 0.5, 0.42, 0.14, 8, P.DARK_STONE)
	model.prism(Vector3(0, 0.14, 0), 0.32, 0.26, 0.06, 8, P.FIRE)
	for i in 4:
		var angle := PI / 4.0 + TAU * i / 4.0
		model.box(Vector3(cos(angle), 0, sin(angle)) * 0.36, Vector3(0.13, 0.42, 0.13), P.STONE, -angle)
	model.prism(Vector3(0, 0.42, 0), 0.48, 0.12, 0.16, 8, P.METAL)


static func _logs(model: LowPoly, at: Vector3) -> void:
	for spot: Vector3 in [Vector3(0, 0, -0.08), Vector3(0, 0, 0.08), Vector3(0, 0.12, 0)]:
		model.box(at + spot, Vector3(0.46, 0.12, 0.13), P.WOOD.lightened(0.05 + spot.y))


static func _chimney(model: LowPoly, at: Vector3, height: float) -> void:
	model.box(at, Vector3(0.14, height, 0.14), P.DARK_STONE)


static func _fence(model: LowPoly) -> void:
	for i in 7:
		var angle := -0.6 + TAU * i / 9.0
		model.box(Vector3(cos(angle) * 0.72, 0, sin(angle) * 0.66), Vector3(0.05, 0.16, 0.05), P.WOOD)
	for spot: Vector2 in [Vector2(0.4, 0.15), Vector2(0.15, 0.45)]:
		model.box(Vector3(spot.x, 0.06, spot.y), Vector3(0.2, 0.12, 0.1), P.CLOTH, spot.x * 3.0)
