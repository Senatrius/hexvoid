extends TestCase


func test_the_hint_names_what_homes_lack() -> void:
	var game := TestWorld.new().start()
	game.put(&"farm", Vector2i(2, 0))
	game.put(&"hut", Vector2i(1, 0))
	game.settlement.workforce.count = 1
	game.settlement.exploration.ruins_explored_count = 1
	TestWorld.advance(game.settlement.upkeep, 120.0)
	check(not game.settlement.upkeep.get_missing().is_empty(), "something is missing")
	var hint := Hints.get_hint(game.world, null)
	check(hint.contains("grain"), "it says what: %s" % hint)


func test_settlers_are_told_what_their_calling_needs() -> void:
	var game := TestWorld.new()
	game.data.add_regions()
	var weavers := CallingDef.new()
	weavers.id = &"weavers"
	weavers.display_name = "Weavers"
	weavers.workshop = game.data.catalog.buildings[&"hut"]
	weavers.regions = [game.data.catalog.regions[&"warm_land"]]
	game.data.catalog.add(weavers)
	game.start()
	var world := game.world
	world.map.get_region(Vector2i(2, 0)).kind = game.data.catalog.regions[&"warm_land"]
	world.current = world.settle(Vector2i(2, 0), World.HOME)
	world.current.storage.known[&"wood"] = true
	check(Hints.get_hint(world, null).contains("calling"), "first that they need one")
	world.callings.take_up(weavers, world.current)
	game.data.catalog.buildings[&"farm"].cost = {}
	world.current.buildings.build(game.data.catalog.buildings[&"farm"], Vector2i(3, 0))
	var hint := Hints.get_hint(world, null)
	check(hint.contains("Weavers need a"), "then its workshop: %s" % hint)


func test_with_nothing_urgent_it_names_the_next_goal() -> void:
	var game := TestWorld.new()
	var metal := game.data.catalog.discoveries[&"metal"]
	metal.display_name = "Metalworking"
	metal.cost = game.data.amounts({&"wood": 100, &"knowledge": 10})
	game.data.catalog.rules.storage.base_capacity = 500.0
	game.start()
	game.put(&"farm", Vector2i(2, 0))
	game.put(&"hut", Vector2i(1, 0))
	game.give({&"wood": 60, &"knowledge": 10})
	var hint := Hints._get_goal_hint(game.world)
	check(hint.contains(metal.display_name)
			and hint.contains(CostText.cost(game.data.amounts({&"wood": 40}))),
			"what is missing: %s" % hint)
	check(not hint.contains("knowledge"), "and nothing else")
	check(not hint.contains("bigger stores"), "it fits")
	game.data.catalog.rules.storage.base_capacity = 50.0
	game.settlement.storage._forget_capacities()
	check(Hints._get_goal_hint(game.world).contains("bigger stores"), "now it doesn't")
