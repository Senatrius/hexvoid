extends TestCase

const TREE := Vector2i(1, -1)

var game := TestWorld.new().with_forests([TREE])
var sites: BuildingSites


func test_town_buildings_touch_the_town() -> void:
	_start()
	check(_can(&"hut", Vector2i(1, 0)), "next to the camp")
	check(not _can(&"hut", Vector2i(2, 0)), "one step off")
	game.put(&"hut", Vector2i(1, 0))
	check(_can(&"hut", Vector2i(2, 0)), "the town grew")
	check(_can(&"hut", TREE), "trees don't box it in")
	check(not _can(&"hut", Vector2i(1, 0)), "taken")


func test_outposts_do_not_make_the_town_grow() -> void:
	_start()
	game.put(&"farm", Vector2i(1, 0))
	check(not _can(&"hut", Vector2i(2, 0)), "a farm isn't town")


func test_the_first_farm_must_reach_the_field() -> void:
	_start()
	check(not _can(&"farm", Vector2i(-3, 0)), "too far")
	check(_can(&"farm", Vector2i(1, 0)), "in reach")
	game.put(&"farm", Vector2i(1, 0))
	check(_can(&"farm", Vector2i(-3, 0)), "later ones go anywhere")


func test_camps_need_trees_and_open_ground() -> void:
	_start()
	check(_can(&"camp", Vector2i(2, -1)), "trees near")
	check(not _can(&"camp", TREE), "on a tree")
	check(not _can(&"camp", Vector2i(-3, 0)), "no trees")


func test_mines_need_an_explored_deposit() -> void:
	game.with_deposit(Vector2i(4, 0), &"ore").with_deposit(Vector2i(-4, 0), &"ore").start()
	sites = game.settlement.construction.sites
	game.settlement.map.explored_caves.erase(Vector2i(-4, 0))
	check(_can(&"mine", Vector2i(4, 0)), "explored")
	check(not _can(&"mine", Vector2i(-4, 0)), "not explored")
	check(not _can(&"mine", Vector2i(2, 0)), "no deposit")
	game.put(&"mine", Vector2i(4, 0))
	check(not _can(&"mine", Vector2i(4, 0)), "taken")


func test_mountain_and_forest_rules() -> void:
	var peak := Vector2i(-2, 0)
	game.terrain.soil.erase(peak)
	game.terrain.mountains[peak] = true
	game.data.building(&"barn").placement_rules = [BuildingDef.Placement.MOUNTAIN]
	game.data.building(&"hut").placement_rules = [BuildingDef.Placement.FOREST]
	_start()
	check(_can(&"barn", peak), "on a mountain")
	check(not _can(&"barn", Vector2i(1, 0)), "not on open land")
	check(_can(&"hut", TREE), "on a forest")
	check(not _can(&"hut", Vector2i(1, 0)), "not without trees")


func test_nothing_can_be_built_out_of_sight_or_on_what_is_there() -> void:
	game.layout.ruins[Vector2i(0, 2)] = true
	game.with_landmark(Vector2i(-2, 0), LandmarkDef.new())
	_start()
	check(sites.is_free(Vector2i(0, 3)), "free land")
	for hex: Vector2i in [Vector2i(0, 7), Vector2i(0, 2), Vector2i(-2, 0), TestWorld.CAMP,
			TestWorld.FIELD]:
		check(not sites.is_free(hex), "%s isn't free" % hex)


func test_fields_spread_from_farms_on_fitting_soil() -> void:
	var field := game.data.tile(&"field")
	_start()
	check(sites.get_planting_sites(field).is_empty(), "no farm")
	game.put(&"farm", Vector2i(1, 0))
	check(sites.can_plant(field, Vector2i(2, 0)), "next to the farm and field")
	check(not sites.can_plant(field, Vector2i(-2, 0)), "next to nothing")
	game.terrain.ground[Vector2i(2, 0)] = TerrainMap.Ground.SAND
	check(not sites.can_plant(field, Vector2i(2, 0)), "nothing grows on sand")


func test_nothing_is_planted_where_the_climate_is_too_harsh() -> void:
	var field := game.data.tile(&"field")
	field.allowed_climate = [TerrainMap.Climate.TEMPERATE]
	var spring := LandmarkDef.new()
	spring.effect = LandmarkDef.Effect.WARM_LAND
	spring.reach = 1
	game.with_landmark(Vector2i(3, -4), spring)
	_start()
	game.put(&"farm", Vector2i(0, -4))
	game.put(&"farm", Vector2i(1, -4))
	check(not sites.can_plant(field, Vector2i(-1, -4)), "too cold")
	check(sites.can_plant(field, Vector2i(2, -4)), "a hot spring warms the land")


func test_groves_and_ice_stay_as_they_are() -> void:
	var grove := LandmarkDef.new()
	grove.effect = LandmarkDef.Effect.PROTECTED_FOREST
	grove.reach = 1
	game.with_landmark(Vector2i(2, -1), grove)
	var lake := LandmarkDef.new()
	lake.effect = LandmarkDef.Effect.FROZEN_LAKE
	lake.reach = 1
	game.with_landmark(Vector2i(-3, 0), lake)
	game.layout.ice = [Vector2i(-2, 0)]
	_start()
	check(not sites.is_free(TREE), "a protected tree")
	check(not sites.is_free(Vector2i(-2, 0)), "ice")


func _start() -> void:
	sites = game.start().settlement.construction.sites


func _can(id: StringName, hex: Vector2i) -> bool:
	return sites.can_place(game.data.building(id), hex)
