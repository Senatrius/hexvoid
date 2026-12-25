extends TestCase

const FARM := Vector2i(3, 1)
const FIELD := TestWorld.FIELD

var game := TestWorld.new()
var settlement: Settlement


func test_workers_gather_into_the_store_of_their_building() -> void:
	_start()
	var farm := game.put(&"farm", FARM, 1)
	_ripen([FIELD])
	TestWorld.advance(settlement.gathering, 1.9)
	check_equal(_get_stored(farm), 0.0, "a new worker has to walk first")
	TestWorld.advance(settlement.gathering, 0.2)
	check_equal(_get_stored(farm), 2.0, "one harvest")
	check_equal(game.get_amount(&"grain"), 0.0, "not at the camp yet")


func test_nobody_works_for_free() -> void:
	_start()
	var farm := game.put(&"farm", FARM)
	_ripen([FIELD])
	TestWorld.advance(settlement.gathering, 10.0)
	check_equal(_get_stored(farm), 0.0, "no workers")


func test_workers_go_round_all_tiles_in_turn() -> void:
	_start()
	game.put(&"farm", FARM, 1)
	var fields: Array[Vector2i] = [FIELD, Vector2i(2, 2), Vector2i(4, 0)]
	game.plant(fields)
	var harvested: Dictionary[Vector2i, bool] = {}
	settlement.land.gathered.connect(func(hex: Vector2i) -> void: harvested[hex] = true)
	for i in 3:
		_ripen(fields)
		TestWorld.advance(settlement.gathering, 2.0)
	check_equal(harvested.size(), 3, "a different one each time")
	check_equal(_get_stored(settlement.buildings.get_at(FARM)), 6.0, "three harvests")


func test_a_full_store_makes_workers_wait() -> void:
	_start()
	var farm := game.put(&"farm", FARM, 1)
	settlement.stores.add(FARM, game.data.amounts({&"grain": 40}))
	_ripen([FIELD])
	TestWorld.advance(settlement.gathering, 5.0)
	check_equal(_get_stored(farm), 40.0, "no room")
	check(settlement.land.is_ready(game.data.tile(&"field"), FIELD), "still ripe")


func test_better_buildings_take_several_tiles_per_trip() -> void:
	game.data.building(&"farm").gathering.tiles_per_trip = 3
	_start()
	var farm := game.put(&"farm", FARM, 1)
	var fields: Array[Vector2i] = [FIELD, Vector2i(2, 2), Vector2i(4, 0), Vector2i(4, 1)]
	game.plant(fields)
	_ripen(fields)
	TestWorld.advance(settlement.gathering, 2.1)
	check_equal(_get_stored(farm), 6.0, "three of four")


func test_the_shown_output_is_what_comes_in() -> void:
	game.with_forests([Vector2i(-3, 0), Vector2i(-3, 1), Vector2i(-4, 1), Vector2i(-4, 2)])
	_start()
	var camp := game.put(&"camp", Vector2i(-2, 0), 1)
	var shown: float = settlement.gathering.get_output_per_minute(camp).get(
			game.data.resource(&"wood"), 0.0)
	check_equal(settlement.gathering.get_useful_worker_count(camp), 1, "4 trees in 20 s, 4 s each")
	TestWorld.advance(settlement.land, 60.0)
	settlement.stores.get_goods(camp.position).clear()
	var gathered := 0.0
	for i in 300:
		TestWorld.advance(settlement.land, 1.0)
		TestWorld.advance(settlement.gathering, 1.0)
		gathered += _get_stored(camp)
		settlement.stores.get_goods(camp.position).clear()
	check_near(gathered / 5.0, shown, "wood per minute", shown * 0.1)


func test_a_building_without_fields_does_nothing() -> void:
	_start()
	var farm := game.put(&"farm", Vector2i(-3, 0), 2)
	TestWorld.advance(settlement.gathering, 5.0)
	check(settlement.gathering.get_output_per_minute(farm).is_empty(), "makes nothing")
	check_equal(settlement.gathering.get_useful_worker_count(farm), 0, "needs nobody")


func _start() -> void:
	settlement = game.start().settlement


func _ripen(hexes: Array[Vector2i]) -> void:
	for hex in hexes:
		settlement.land.set_amount(game.data.tile(&"field"), hex, 1.0)


func _get_stored(building: BuildingInstance) -> float:
	return settlement.stores.get_total(building.position)
