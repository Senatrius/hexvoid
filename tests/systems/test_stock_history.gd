extends TestCase

var game := TestWorld.new()
var storage: CampStorage
var history: StockHistory
var ore: ResourceDef


func _start() -> void:
	game.start()
	storage = game.settlement.storage
	history = game.settlement.history
	ore = game.data.resource(&"ore")


func test_it_writes_down_what_comes_and_goes() -> void:
	_start()
	for minute in 3:
		storage.store(ore, 30.0)
		storage.add(&"ore", -10.0)
		TestWorld.advance(history, 60.0)
	check_equal(Array(_get_line(0, StockHistory.Line.STOCK)), [20.0, 40.0, 60.0], "stock")
	check_near(history.get_recent(ore, StockHistory.Line.COMES_IN), 30.0, "per minute", 0.1)
	check_near(history.get_recent(ore, StockHistory.Line.USED), 10.0, "per minute", 0.1)
	check_equal(storage.came[&"ore"], 90.0, "altogether")


func test_spending_is_not_using() -> void:
	_start()
	storage.store(ore, 50.0)
	storage.pay(game.data.amounts({&"ore": 40}))
	TestWorld.advance(history, 60.0)
	check_equal(history.get_recent(ore, StockHistory.Line.USED), 0.0, "the player did that")


func test_only_so_much_is_kept() -> void:
	_start()
	storage.store(ore, 5.0)
	TestWorld.advance(history, 60.0 * 70.0)
	var hour := history.spans[0]
	check_equal(hour.count, 60, "no more than an hour")
	check_equal(_get_line(0, StockHistory.Line.STOCK).size(), 60, "in every line")
	game.give({&"coal": 5})
	TestWorld.advance(history, 60.0)
	var coal := hour.get_line(&"coal", StockHistory.Line.STOCK)
	check_equal([coal.size(), coal[0], coal[59]], [60, 0.0, 5.0], "new goods start late")
	check_equal(history.spans[1].count, 2, "every half hour")


func test_time_away_is_written_down_and_all_of_it_saved() -> void:
	_start()
	game.put(&"farm", Vector2i(1, 0), 1)
	game.settlement.land.plant(game.data.catalog.tiles[&"field"], Vector2i(2, 0))
	game.world.pass_time(4.0 * 3600.0)
	check_equal(history.spans[1].count, 8, "four hours")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog).current
	for i in history.spans.size():
		for line: StockHistory.Line in StockHistory.Line.values():
			check_equal(loaded.history.spans[i].get_line(&"grain", line),
					history.spans[i].get_line(&"grain", line), "span %d, line %d" % [i, line])
	check_equal(loaded.storage.came, storage.came, "totals")


func test_the_report_knows_who_makes_and_uses_what() -> void:
	_start()
	game.give({&"ore": 10, &"coal": 10})
	var smith := game.put(&"smith", Vector2i(-1, 0), 2)
	TestWorld.advance(game.world, 60.0)
	var found := {}
	for entry in GoodsReport.make(game.world):
		found[entry.resource.id] = entry
	check_equal(found[&"bar"].makers, [smith] as Array[BuildingInstance], "makes bars")
	check_equal(found[&"bar"].worker_count, 2, "both of them")
	check(found[&"bar"].is_being_made(), "right now")
	check_equal(found[&"ore"].users, [smith] as Array[BuildingInstance], "out of ore")
	check(found[&"ore"].shortage != null, "which is gone")
	check(found[&"coal"].makers.is_empty(), "nobody digs coal")
	check(not found.has(&"meat"), "never seen")


func _get_line(index: int, line: StockHistory.Line) -> PackedFloat32Array:
	return history.spans[index].get_line(&"ore", line)
