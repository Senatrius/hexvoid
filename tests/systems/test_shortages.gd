extends TestCase
## What runs short, and the work that idle people get because of it.

const MINE := Vector2i(2, 0)

var game := TestWorld.new().with_deposit(MINE, &"ore")
var settlement: Settlement
var shortages: Shortages
var jobs: JobFinder


func _start() -> void:
	game.start()
	settlement = game.settlement
	var rules := game.data.catalog.rules.workers
	shortages = Shortages.new(game.world, rules)
	jobs = JobFinder.new(settlement, shortages, rules)


func test_all_is_well_at_first() -> void:
	_start()
	check(shortages.get_all().is_empty(), "nothing is used yet")
	check(jobs.plan().is_empty(), "nobody is idle")


func test_an_empty_stock_that_nobody_fills() -> void:
	_start()
	game.give({&"coal": 1000})
	game.put(&"smith", Vector2i(-1, 0), 1)
	var shortage := _get_only()
	check_equal(shortage.resource.id, &"ore", "coal is there")
	check_equal(shortage.minutes, 0.0, "right now")
	check_near(shortage.missing, 12.0, "2 every 10 seconds")
	check_equal(shortage.cause, Shortages.Cause.NO_MAKER, "no mine")
	var mine := game.put(&"mine", MINE)
	shortage = _get_only()
	check_equal(shortage.cause, Shortages.Cause.NOBODY_WORKS, "an empty mine")
	check_equal(shortage.maker, mine, "that one")
	mine.worker_count = 2
	check(shortages.get_all().is_empty(), "12 a minute are enough")
	mine.worker_count = 0
	settlement.workforce.count = 3
	check_equal(jobs.plan(), [mine, mine] as Array[BuildingInstance], "both go there")
	check_equal(mine.worker_count, 0, "a plan changes nothing")
	check_equal(jobs.give_work(), 2, "now they do")
	check_equal(mine.worker_count, 2, "at work")
	check(shortages.get_all().is_empty(), "solved")


func test_a_falling_stock_is_told_in_time() -> void:
	_start()
	game.give({&"ore": 1000, &"coal": 100})
	game.put(&"smith", Vector2i(-1, 0), 1)
	TestWorld.advance(settlement, 60.0)
	check(shortages.get_all().is_empty(), "too soon to say")
	TestWorld.advance(settlement, 180.0)
	var shortage := _get_only()
	check_equal(shortage.resource.id, &"coal", "ore lasts longer")
	check_near(shortage.minutes, game.get_amount(&"coal") / 6.0, "6 a minute", 0.5)
	settlement.storage.pay(game.data.amounts({&"coal": 40}))
	TestWorld.advance(settlement, 10.0)
	check_near(_get_only().missing, 6.0, "spending isn't using up", 0.3)


func test_wagon_loads_are_left_out() -> void:
	_start()
	var ore := game.data.resource(&"ore")
	TestWorld.advance(settlement, 120.0)
	settlement.storage.unload(ore, 50.0)
	TestWorld.advance(settlement, 20.0)
	check_equal(game.get_amount(&"ore"), 50.0, "unloaded")
	check_near(settlement.trends.get_per_minute(ore), 0.0, "but no steady income")


func test_trends_are_saved_and_start_again() -> void:
	_start()
	var grain := game.data.resource(&"grain")
	game.give({&"grain": 1000})
	game.put(&"hut", Vector2i(-1, 0))
	TestWorld.advance(settlement, 180.0)
	var measured := settlement.trends.get_per_minute(grain)
	check_near(measured, -60.0, "what a hut eats", 3.0)
	settlement.trends.start_again()
	check_equal(settlement.trends.get_per_minute(grain), measured, "still known")
	var loaded := StockTrends.new(settlement.storage, settlement.workforce)
	loaded.load_save_data(settlement.trends.to_save_data())
	check_equal(loaded.get_per_minute(grain), measured, "also after loading")
	var farm := game.put(&"farm", Vector2i(1, 0), 1)
	settlement.workforce.unassign(farm)
	check_equal(settlement.trends.get_per_minute(grain), 0.0, "until someone works elsewhere")


func test_work_does_not_cause_a_shortage() -> void:
	_start()
	var smith := game.put(&"smith", Vector2i(-1, 0))
	settlement.workforce.count = 1
	game.give({&"ore": 100, &"coal": 100})
	check(jobs.plan().is_empty(), "the ore wouldn't last")
	game.give({&"ore": 4000, &"coal": 4000})
	check_equal(jobs.plan(), [smith] as Array[BuildingInstance], "now it does")


func test_nobody_makes_what_there_is_enough_of() -> void:
	_start()
	var ore := game.data.resource(&"ore")
	game.put(&"mine", MINE)
	settlement.workforce.count = 1
	check_equal(jobs.plan().size(), 1, "there is room for ore")
	settlement.storage.store(ore, settlement.storage.get_capacity(ore))
	check(jobs.plan().is_empty(), "the stores are full")


func test_people_who_work_for_nothing() -> void:
	_start()
	var stalls := Stalls.new(game.world)
	var mine := game.put(&"mine", MINE, 4)
	check(stalls.get_all().is_empty(), "there is room")
	game.give({&"ore": 1000, &"coal": 100})
	check_equal(game.get_amount(&"ore"), 1000.0, "full")
	var stall: Stalls.Stall = stalls.get_all()[0]
	check_equal(stall.resource.id, &"ore", "of ore")
	check_equal(stall.idle_count, 4, "all of them")
	check_equal(stall.places, [mine] as Array[BuildingInstance], "there")
	var made: float = settlement.carriers.get_delivered_per_minute(mine,
			settlement.goods.get_output_per_minute(mine)).values()[0]
	game.put(&"smith", Vector2i(-1, 0), 1)
	check_equal(stalls.get_all()[0].idle_count, floori(4 * (1.0 - 12.0 / made)),
			"a smith uses some of it")


func test_people_who_work_for_nothing_can_move() -> void:
	_start()
	# The small stores here don't last long.
	game.data.catalog.rules.workers.lasting_minutes = 10.0
	var stalls := Stalls.new(game.world)
	var mine := game.put(&"mine", MINE, 3)
	settlement.workforce.count = 3
	game.give({&"ore": 1000, &"coal": 1000})
	check(jobs.plan_moves(stalls.get_all()).is_empty(), "nowhere to go")
	var smith := game.put(&"smith", Vector2i(-1, 0))
	var moves := jobs.plan_moves(stalls.get_all())
	check(not moves.is_empty(), "bars are of use")
	check_equal(moves[0].from, mine, "out of the mine")
	check_equal(moves[0].to, smith, "into the smithy")
	check_equal([mine.worker_count, smith.worker_count], [3, 0], "a plan changes nothing")
	check_equal(jobs.move(stalls.get_all()), moves.size(), "now they go")
	check_equal(smith.worker_count, moves.size(), "at work")
	check_equal(settlement.workforce.get_idle_count(), 0, "nobody is lost")
	game.give({&"bar": 950})
	mine.worker_count = 3
	smith.worker_count = 0
	check(jobs.plan_moves(stalls.get_all()).is_empty(), "not for a store that is nearly full")


func _get_only() -> Shortages.Shortage:
	var all := shortages.get_all()
	check_equal(all.size(), 1, "one shortage")
	return all[0]
