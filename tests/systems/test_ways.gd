extends TestCase

const FAR := Vector2i(5, 0)

var game := TestWorld.new()
var ways: Ways


func test_the_shortest_way_leads_to_the_camp() -> void:
	_start()
	game.put(&"farm", FAR)
	var way := ways.get_way_to_camp(FAR)
	check_equal(way.hexes.size(), 6, "both ends included")
	check_equal(way.hexes.front(), FAR, "starts at the farm")
	check_equal(way.hexes.back(), TestWorld.CAMP, "ends at the camp")


func test_ways_join_roads_and_go_round_buildings() -> void:
	game.layout.old_roads = [Vector2i(4, 1), Vector2i(3, 1), Vector2i(2, 1), Vector2i(1, 1),
			Vector2i(0, 1)]
	_start()
	game.put(&"farm", FAR)
	check(ways.get_way_to_camp(FAR).hexes.has(Vector2i(2, 1)), "takes the road")
	var seconds := ways.get_way_to_camp(FAR).seconds
	game.put(&"farm", Vector2i(2, 1))
	check(not ways.get_way_to_camp(FAR).hexes.has(Vector2i(2, 1)), "not through a farm")
	check(ways.get_way_to_camp(FAR).seconds > seconds, "which takes longer")


func test_paving_only_helps_on_roads() -> void:
	game.layout.old_roads = [Vector2i(4, 0), Vector2i(3, 1), Vector2i(2, 1), Vector2i(1, 1)]
	_start()
	game.put(&"farm", FAR)
	game.put(&"farm", Vector2i(0, -5))
	var by_road := ways.get_way_to_camp(FAR).seconds
	var by_land := ways.get_way_to_camp(Vector2i(0, -5)).seconds
	game.world.bonuses.set_source(Bonuses.Source.DISCOVERY, &"a",
			[TestData.modifier(ModifierDef.Stat.ROAD_SPEED, 1.0)])
	var saved_by_road := by_road - ways.get_way_to_camp(FAR).seconds
	var saved_by_land := by_land - ways.get_way_to_camp(Vector2i(0, -5)).seconds
	check(saved_by_road > 2.0 * saved_by_land, "the last step into the paved town aside")


func test_a_blocked_building_has_no_way() -> void:
	for hex in HexMath.neighbors(FAR):
		game.terrain.soil.erase(hex)
		game.terrain.mountains[hex] = true
	_start()
	game.put(&"farm", FAR)
	check(not ways.get_way_to_camp(FAR).exists(), "mountains all around")


func test_the_town_is_paved() -> void:
	_start()
	game.put(&"farm", FAR)
	var seconds := ways.get_way_to_camp(FAR).seconds
	for x in [1, 2, 3]:
		game.settlement.land.clear(Vector2i(x, 0))
		game.put(&"hut", Vector2i(x, 0))
	check(ways.get_way_to_camp(FAR).seconds < seconds, "faster through the town")


func test_goods_go_to_the_nearest_building_that_uses_them() -> void:
	game.with_deposit(FAR, &"ore")
	_start()
	game.put(&"mine", FAR)
	# The nearest first, so being the last one doesn't help.
	game.put(&"smith", Vector2i(3, 1))
	game.put(&"smith", Vector2i(-3, 0))
	check_equal(ways.get_target(FAR), RegionMap.NOWHERE, "to the camp unless switched")
	check_equal(ways.get_possible_suppliers(game.settlement.buildings.get_at(Vector2i(3, 1))).size(),
			1, "the mine is in reach")
	ways.set_sends_to_production(FAR, true)
	check_equal(ways.get_target(FAR), Vector2i(3, 1), "the nearest")
	game.settlement.buildings.remove(Vector2i(3, 1))
	check_equal(ways.get_target(FAR), Vector2i(-3, 0), "the other one")
	game.settlement.production.set_recipe(game.settlement.buildings.get_at(Vector2i(-3, 0)),
			game.data.catalog.recipes[&"write"])
	check_equal(ways.get_target(FAR), RegionMap.NOWHERE, "nobody uses ore any more")


func test_the_player_can_choose_where_goods_go() -> void:
	game.with_deposit(FAR, &"ore")
	_start()
	game.put(&"mine", FAR)
	var near := Vector2i(3, 1)
	var other := Vector2i(-3, 0)
	game.put(&"smith", near)
	game.put(&"smith", other)
	game.put(&"farm", Vector2i(0, 4))
	check_equal(ways.get_possible_targets(FAR).size(), 2, "both smithies, not the farm")
	check(not ways.choose_target(FAR, Vector2i(0, 4)), "a farm has no use for ore")
	check(ways.choose_target(FAR, other), "the one further away")
	check_equal(ways.get_target(FAR), other, "that one")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog).current
	check_equal(loaded.ways.get_target(FAR), other, "also after loading")
	game.settlement.buildings.remove(other)
	check_equal(ways.get_target(FAR), near, "the nearest once it is gone")
	check(not ways.is_target_chosen(FAR), "that wasn't the player")
	ways.choose_target(FAR, near)
	ways.set_sends_to_production(FAR, false)
	ways.set_sends_to_production(FAR, true)
	check(not ways.is_target_chosen(FAR), "starts with the nearest again")


func _start() -> void:
	ways = game.start().settlement.ways
