extends TestCase
## The camp itself: a building like any other, except that it is always there.

var game := TestWorld.new()


func test_the_camp_can_be_rebuilt_but_never_taken_down() -> void:
	var better := _add_better_camp()
	better.pop_capacity = 5
	game.start().give({&"grain": 20})
	var construction := game.settlement.construction
	check_equal(game.settlement.workforce.get_housing(), 2, "room at first")
	check(construction.rebuild(TestWorld.CAMP), "rebuilt")
	check_equal(game.settlement.workforce.get_housing(), 5, "more room")
	check(not construction.demolish(TestWorld.CAMP), "stays")
	check_equal(construction.get_problem(TestWorld.CAMP), Construction.Problem.CAMP, "why")
	check(not construction.is_known(game.data.catalog.rules.camp), "nobody can build a second")


func test_a_fire_teaches_while_playing_and_while_away() -> void:
	game.data.catalog.rules.camp.income = game.data.amounts({&"knowledge": 6})
	game.start()
	TestWorld.advance(game.settlement, 30.0)
	check_near(game.get_amount(&"knowledge"), 3.0, "6 a minute")
	game.world.pass_time(60.0)
	check_near(game.get_amount(&"knowledge"), 9.0, "the same while away")
	game.world.pass_time(1000000.0)
	check_near(game.get_amount(&"knowledge"), 1000.0, "no more than fits")


func test_the_camp_is_saved_and_older_saves_get_one() -> void:
	game.data.catalog.add(_add_better_camp())
	game.start().give({&"grain": 20})
	game.settlement.construction.rebuild(TestWorld.CAMP)
	var data := game.world.to_save_data()
	check_equal(_load_camp(data).id, &"better", "as it was")
	data.settlements[0].buildings.erase(TestWorld.CAMP)
	check_equal(_load_camp(data).id, &"center", "a plain one")


func _add_better_camp() -> BuildingDef:
	var better := BuildingDef.new()
	better.id = &"better"
	better.tier = 2
	better.cost = game.data.amounts({&"grain": 20})
	game.data.catalog.rules.camp.tier_upgrade = better
	return better


func _load_camp(data: Dictionary) -> BuildingDef:
	var world := World.from_save_data(data, game.data.catalog)
	return world.current.buildings.get_at(TestWorld.CAMP).definition
