extends TestCase

const HEX := Vector2i(4, 0)

var game := TestWorld.new().with_deposit(HEX, &"ore")


func test_miners_dig_up_what_lies_there() -> void:
	game.start()
	var mine := game.put(&"mine", HEX, 2)
	TestWorld.advance(game.settlement.mining, 50.0)
	check_near(_get_stored(&"ore"), 10.0, "10 s each, two miners")
	check_near(game.settlement.mining.get_output_per_minute(mine)[game.data.resource(&"ore")],
			12.0, "as shown")


func test_a_full_store_stops_the_mine() -> void:
	game.start()
	game.put(&"mine", HEX, 5)
	TestWorld.advance(game.settlement.mining, 300.0)
	check_near(_get_stored(&"ore"), 40.0, "four loads")


func test_deep_mines_find_a_second_kind() -> void:
	game.data.building(&"mine").gathering.second_deposit_share = 0.25
	game.start()
	var mine := game.put(&"mine", HEX, 2)
	check(game.settlement.mining.get_second_deposit(mine) == game.data.resource(&"coal"),
			"the only other one")
	TestWorld.advance(game.settlement.mining, 100.0)
	check_near(_get_stored(&"ore"), 20.0, "ore")
	check_near(_get_stored(&"coal"), 5.0, "every fourth piece brings one")


func test_rare_finds_never_come_up_by_chance() -> void:
	game.data.building(&"mine").gathering.second_deposit_share = 0.25
	game.data.resource(&"coal").occurance = 0.0
	game.start()
	check(game.settlement.mining.get_second_deposit(game.put(&"mine", HEX)) == null, "nothing")


func _get_stored(id: StringName) -> float:
	return game.settlement.stores.get_amount(HEX, game.data.resource(id))
