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
