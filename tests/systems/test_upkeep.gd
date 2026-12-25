extends TestCase

# Far from everything, so nothing keeps the homes warm.
const HOME := Vector2i(-3, 1)

var game := TestWorld.new()
var upkeep: Upkeep


func test_homes_use_up_what_they_need() -> void:
	_start({&"grain": 100, &"wood": 10})
	game.put(&"hut", HOME)
	TestWorld.advance(upkeep, 30.0)
	check_near(game.get_amount(&"grain"), 70.0, "60 a minute")
	check_near(game.get_amount(&"wood"), 7.0, "6 a minute")
	check_near(upkeep.get_settlement_speed(), 1.0, "all is well")


func test_a_shortage_slows_workers_but_never_stops_them() -> void:
	_start({&"wood": 1000})
	game.put(&"hut", HOME)
	TestWorld.advance(upkeep, 600.0)
	# Half of the needs are missing in a home for two of four, and a worker without
	# anything still works at half speed.
	check_near(upkeep.get_settlement_speed(), 0.875, "1 - 0.5 x (2 x 0.5) / 4", 0.01)
	check_equal(upkeep.get_missing(), [game.data.resource(&"grain")] as Array[ResourceDef], "missing")
	game.give({&"grain": 1000})
	TestWorld.advance(upkeep, 200.0)
	check_near(upkeep.get_settlement_speed(), 1.0, "recovers, without a debt", 0.01)


func test_cold_burns_more_fuel_and_neighbours_keep_warm() -> void:
	_start({})
	var hut := game.data.building(&"hut")
	var wood := game.data.resource(&"wood")
	var grain := game.data.resource(&"grain")
	check_near(upkeep.get_needs(hut, HOME)[wood], 6.0, "alone")
	check_near(upkeep.get_needs(hut, Vector2i(0, -4))[wood], 12.0, "in the cold")
	check_near(upkeep.get_needs(hut, Vector2i(0, -4))[grain], 60.0, "food stays the same")
	check_near(upkeep.get_needs(hut, Vector2i(1, 0))[wood], 4.8, "next to the camp")
	game.put(&"hut", HOME + Vector2i(1, 0))
	check_near(upkeep.get_needs(hut, HOME)[wood], 5.4, "next to a hut")
	game.data.building(&"hut").warmth = 5.0
	check_near(upkeep.get_needs(hut, HOME)[wood], 1.8, "never for nothing")


func test_more_room_means_more_needs() -> void:
	_start({})
	game.world.modifiers.set_source(Modifiers.Source.RESEARCH, &"a",
			[TestData.modifier(ModifierDef.Stat.HOUSING, 1.0, [&"home"]),
			TestData.modifier(ModifierDef.Stat.FOOD_NEEDS, -0.5)])
	var needs := upkeep.get_needs(game.data.building(&"hut"), HOME)
	check_near(needs[game.data.resource(&"grain")], 45.0, "60 x 3/2 x 0.5")
	check_near(needs[game.data.resource(&"wood")], 9.0, "6 x 3/2")


func test_meat_stands_in_for_grain() -> void:
	_start({&"grain": 300, &"meat": 100, &"wood": 10})
	game.put(&"hut", HOME)
	upkeep.consume(60.0)
	check_near(game.get_amount(&"grain"), 255.0, "three quarters of 60")
	check_near(game.get_amount(&"meat"), 85.0, "one quarter")
	game.settlement.storage.set_amount(&"grain", 0)
	upkeep.consume(60.0)
	check_near(game.get_amount(&"meat"), 25.0, "all of it")
	check_near(upkeep.get_supply(game.data.resource(&"grain")), 1.0, "nobody is hungry")


func test_one_stand_in_can_count_for_several() -> void:
	game.data.resource(&"bar").replaces = game.data.resource(&"grain")
	game.data.resource(&"bar").replaces_amount = 3.0
	_start({&"grain": 60, &"meat": 60, &"bar": 60, &"wood": 10})
	game.put(&"hut", HOME)
	upkeep.consume(60.0)
	# Worth 60 + 60 + 180, of which 60 are eaten: a fifth of each.
	for id: StringName in [&"grain", &"meat", &"bar"]:
		check_near(game.get_amount(id), 48.0, id)


func test_workplaces_only_need_upkeep_while_someone_works() -> void:
	game.data.building(&"smith").upkeep = game.data.amounts({&"coal": 60})
	_start({&"coal": 10})
	var smith := game.put(&"smith", Vector2i(1, 0))
	TestWorld.advance(upkeep, 5.0)
	check_equal(game.get_amount(&"coal"), 10.0, "empty")
	smith.worker_count = 1
	TestWorld.advance(upkeep, 5.0)
	check_near(game.get_amount(&"coal"), 5.0, "one a second")
	TestWorld.advance(upkeep, 300.0)
	check_near(upkeep.get_workplace_speed(smith), 0.5, "slow without it", 0.01)
	check_near(upkeep.get_settlement_speed(), 1.0, "the others don't care")


func _start(stock: Dictionary) -> void:
	upkeep = game.start().give(stock).settlement.upkeep
