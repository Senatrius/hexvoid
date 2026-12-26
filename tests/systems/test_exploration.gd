extends TestCase

const RUINS := Vector2i(2, 0)
const CAVE := Vector2i(-2, 0)

var game := TestWorld.new().with_deposit(CAVE, &"ore").with_deposit(Vector2i(-4, 0), &"coal")
var exploration: Exploration


func test_ruins_need_a_worker_and_give_more_each_time() -> void:
	game.layout.ruins = {RUINS: true, Vector2i(0, 3): true, Vector2i(8, 0): true}
	_start()
	var workforce := game.settlement.workforce
	var storage := game.settlement.storage
	check(not exploration.explore_ruins(RUINS, workforce, storage), "nobody to send")
	workforce.count = 1
	check(exploration.explore_ruins(RUINS, workforce, storage), "explored")
	check_equal(game.get_amount(&"grain"), 10.0, "first")
	check(not exploration.explore_ruins(RUINS, workforce, storage), "only once")
	check(exploration.explore_ruins(Vector2i(0, 3), workforce, storage), "second")
	check_equal(game.get_amount(&"grain"), 40.0, "three times more")
	check(not exploration.explore_ruins(Vector2i(8, 0), workforce, storage), "out of sight")


func test_caves_cost_more_each_time_and_teach() -> void:
	_start()
	game.settlement.map.explored_caves.clear()
	game.give({&"grain": 350})
	var storage := game.settlement.storage
	check(exploration.explore_cave(CAVE, storage), "first")
	check(game.settlement.map.get_known_deposit(CAVE) == game.data.resource(&"ore"), "ore inside")
	check(exploration.explore_cave(Vector2i(-4, 0), storage), "second")
	check_equal(game.get_amount(&"grain"), 50.0, "100 + 200")
	check_equal(game.get_amount(&"knowledge"), 10.0, "5 each")


func test_caves_can_need_a_discovery_first() -> void:
	var metal := game.data.catalog.discoveries[&"metal"]
	game.data.catalog.rules.exploration.cave_discovery = metal
	_start()
	game.settlement.map.explored_caves.clear()
	game.give({&"grain": 1000, &"knowledge": 100})
	var storage := game.settlement.storage
	check(not exploration.explore_cave(CAVE, storage), "nobody knows how")
	check_equal(game.get_amount(&"grain"), 1000.0, "and nothing is spent")
	game.world.discoveries.make(metal, storage)
	check(exploration.explore_cave(CAVE, storage), "now they do")


func test_finding_a_lookout_reveals_and_teaches() -> void:
	var tower := LandmarkDef.new()
	tower.effect = LandmarkDef.Effect.LOOKOUT
	tower.reach = 2
	tower.amount = 50.0
	game.data.catalog.rules.exploration.camp_sight = 3
	game.with_landmark(Vector2i(0, 5), tower)
	_start()
	check(not game.settlement.map.revealed.has(Vector2i(0, 7)), "hidden")
	game.settlement.map.reveal_around(Vector2i(0, 4), 1)
	check(game.settlement.map.revealed.has(Vector2i(0, 7)), "shown by the tower")
	check_equal(game.get_amount(&"knowledge"), 50.0, "learnt")


func test_finding_any_other_landmark_is_only_news() -> void:
	game.data.catalog.rules.exploration.camp_sight = 3
	game.with_landmark(Vector2i(0, 5), LandmarkDef.new())
	_start()
	var found: Array[LandmarkDef] = []
	game.settlement.landmark_found.connect(
			func(landmark: LandmarkDef) -> void: found.append(landmark))
	game.settlement.map.reveal_around(Vector2i(0, 4), 1)
	check_equal(found.size(), 1, "told once")
	check_equal(game.get_amount(&"knowledge"), 0.0, "nothing learnt")


func test_clover_makes_the_nearest_soil_better() -> void:
	var clover := LandmarkDef.new()
	clover.effect = LandmarkDef.Effect.IMPROVE_SOIL
	clover.reach = 1
	clover.amount = 1.0
	game.with_landmark(Vector2i(0, 4), clover)
	_start()
	game.settlement.map.tick(59.0)
	check_equal(_count_rich(), 0, "not yet")
	game.settlement.map.tick(1.0)
	check_equal(_count_rich(), 1, "after a minute")
	game.settlement.map.tick(6000.0)
	check_equal(_count_rich(), 6, "all around it, then it stops")


func test_a_hot_spring_makes_cold_land_mild() -> void:
	var spring := LandmarkDef.new()
	spring.effect = LandmarkDef.Effect.WARM_LAND
	spring.reach = 1
	game.with_landmark(Vector2i(0, -4), spring)
	_start()
	check_equal(game.settlement.map.get_climate(Vector2i(1, -4)), TerrainMap.Climate.TEMPERATE, "near")
	check_equal(game.settlement.map.get_climate(Vector2i(3, -4)), TerrainMap.Climate.COLD, "further off")


func _start() -> void:
	exploration = game.start().settlement.exploration


func _count_rich() -> int:
	return game.terrain.soil.values().count(TerrainMap.Soil.RICH)
