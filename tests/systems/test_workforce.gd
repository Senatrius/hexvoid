extends TestCase

var game := TestWorld.new()
var workforce: Workforce


func test_hiring_needs_work_room_and_the_price() -> void:
	_start()
	game.give({&"grain": 100})
	check(not workforce.hire(), "nothing to do yet")
	game.put(&"farm", Vector2i(1, 0))
	check(workforce.hire(), "first")
	check(workforce.hire(), "second")
	check_equal(game.get_amount(&"grain"), 70.0, "10 + 20")
	check(not workforce.hire(), "the camp is full")
	game.put(&"hut", Vector2i(-1, 0))
	check_equal(workforce.get_housing(), 4, "camp and hut")
	check(workforce.hire(), "third")
	check(not workforce.hire(), "80 is too much")


func test_workers_are_assigned_and_removed() -> void:
	_start()
	var farm := game.put(&"farm", Vector2i(1, 0))
	check(not workforce.assign(farm), "nobody there")
	workforce.count = 1
	check(workforce.assign(farm), "assigned")
	check(not workforce.assign(farm), "nobody idle")
	check(not workforce.assign(game.put(&"hut", Vector2i(-1, 0))), "no work in a hut")
	check(workforce.unassign(farm), "removed")
	check(not workforce.unassign(farm), "nobody there any more")
	check_equal(workforce.get_idle_count(), 1, "idle")


func test_workers_are_spread_over_buildings_of_a_kind() -> void:
	_start()
	workforce.count = 3
	var smiths := [game.put(&"smith", Vector2i(1, 0)), game.put(&"smith", Vector2i(-1, 0))]
	for i in 3:
		workforce.assign_to_kind(game.data.building(&"smith"))
	var counts := smiths.map(func(smith: BuildingInstance) -> int: return smith.worker_count)
	counts.sort()
	check_equal(counts, [1, 2], "as even as it gets")
	workforce.unassign_from_kind(game.data.building(&"smith"))
	check_equal(smiths[0].worker_count + smiths[1].worker_count, 2, "one less")
	check_equal(smiths[0].worker_count, smiths[1].worker_count, "taken from the fuller one")


func test_research_adds_room_and_lowers_the_price() -> void:
	_start()
	game.put(&"hut", Vector2i(1, 0))
	game.world.modifiers.set_source(Modifiers.Source.RESEARCH, &"a",
			[TestData.modifier(ModifierDef.Stat.HOUSING, 1.0, [&"home"]),
			TestData.modifier(ModifierDef.Stat.WORKER_PRICE, 1.0)])
	check_equal(workforce.get_housing(), 5, "one more in the hut, not in the camp")
	check_equal(workforce.get_cost(), game.data.amounts({&"grain": 5}), "half the price")


func _start() -> void:
	workforce = game.start().settlement.workforce
