extends TestCase
## A small working settlement with a bit of everything, for what involves all
## systems at once.

const MINE := Vector2i(5, 0)
const SAVE_PATH := "user://test_save.json"

var game := TestWorld.new()


func test_a_loaded_game_goes_on_like_the_saved_one() -> void:
	_start_busy_settlement()
	game.world.discoveries.make(game.data.catalog.discoveries[&"metal"], game.settlement.storage)
	game.world.research.buy(game.data.catalog.research[&"axes"], BuyAmount.levels(1),
			game.settlement.storage)
	TestWorld.advance(game.world, 47.0)
	check(SaveFile.write(SAVE_PATH, game.world.to_save_data()), "written")
	var loaded := World.from_save_data(SaveFile.read(SAVE_PATH), game.data.catalog)
	_compare(loaded, "right after loading", 0.0001)
	TestWorld.advance(game.world, 60.0)
	TestWorld.advance(loaded, 60.0)
	# JSON drops the last digit of some numbers, so one harvest may fall a tick later.
	_compare(loaded, "a minute later", 12.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


## Whatever a system saves, it has to get back.
func test_nothing_is_forgotten_when_loading() -> void:
	game.data.building(&"mine").gathering.second_deposit_share = 0.3
	_start_busy_settlement()
	game.world.discoveries.make(game.data.catalog.discoveries[&"metal"], game.settlement.storage)
	game.world.research.buy(game.data.catalog.research[&"axes"], BuyAmount.levels(1),
			game.settlement.storage)
	game.settlement.ways.set_sends_to_production(MINE, true)
	game.settlement.construction.build(game.data.building(&"barn"), Vector2i(1, 0))
	game.settlement.production.set_recipe(game.settlement.buildings.get_at(Vector2i(0, 1)),
			game.data.catalog.recipes[&"write"])
	game.settlement.reserves.set_share(game.data.resource(&"coal"), 0.2)
	TestWorld.advance(game.world, 47.0)
	var data := game.world.to_save_data()
	var again := World.from_save_data(data, game.data.catalog).to_save_data()
	for part: String in data:
		if part != "settlements":
			check(data[part] == again[part], "%s comes back" % part)
	for part: String in data.settlements[0]:
		check(not data.settlements[0][part].is_empty() if data.settlements[0][part] is Dictionary
				else true, "%s has something to forget" % part)
		check(data.settlements[0][part] == again.settlements[0][part], "%s comes back" % part)


func test_things_that_no_longer_exist_are_left_out() -> void:
	_start_busy_settlement()
	game.put(&"barn", Vector2i(1, 0))
	var data := game.world.to_save_data()
	game.data.catalog.buildings.erase(&"barn")
	game.data.catalog.resources.erase(&"meat")
	var loaded := World.from_save_data(data, game.data.catalog)
	check(loaded.current.buildings.get_at(Vector2i(1, 0)) == null, "no barn")
	TestWorld.advance(loaded, 5.0)


func test_damaged_saves_are_set_aside() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string("{ nonsense")
	file.close()
	check(SaveFile.read(SAVE_PATH).is_empty(), "not used")
	check(FileAccess.file_exists(SAVE_PATH + ".broken"), "kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH + ".broken"))


func test_time_away_matches_playing() -> void:
	_check_time_away({&"grain": 50, &"wood": 50, &"knowledge": 20})


func test_time_away_matches_playing_with_hungry_homes() -> void:
	game.data.building(&"hut").upkeep = game.data.amounts({&"grain": 90, &"wood": 6})
	_check_time_away({&"wood": 50})


func test_no_time_changes_nothing() -> void:
	_start_busy_settlement()
	var before := game.settlement.storage.resources.duplicate()
	game.world.pass_time(0.0)
	game.world.pass_time(-100.0)
	check_equal(game.settlement.storage.resources, before, "stock")


func test_a_world_leaves_nothing_behind() -> void:
	_start_busy_settlement()
	var world: WeakRef = weakref(game.world)
	var settlement: WeakRef = weakref(game.settlement)
	game = null
	check(world.get_ref() == null, "the world is freed")
	check(settlement.get_ref() == null, "so is the settlement")


func _check_time_away(stock: Dictionary) -> void:
	const SECONDS := 1800.0
	# Large stores, so what is compared is work and not caps.
	game.data.catalog.rules.storage.base_capacity = 1e6
	_start_busy_settlement()
	game.settlement.storage.resources.clear()
	game.give(stock)
	# Lets carriers and roads get going first.
	TestWorld.advance(game.world, 300.0)
	var away := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	var before := game.settlement.storage.resources.duplicate()
	TestWorld.advance(game.world, SECONDS)
	away.pass_time(SECONDS)
	for id: StringName in game.data.catalog.resources:
		var played: float = game.get_amount(id) - before.get(id, 0.0)
		var passed: float = away.current.storage.get_amount(id) - before.get(id, 0.0)
		# Up to a tenth off, and two carrier loads that were still on their way.
		check_near(passed, played, "%s made while away" % id, absf(played) * 0.1 + 20.0)
	check_near(away.current.upkeep.get_settlement_speed(),
			game.settlement.upkeep.get_settlement_speed(), "work speed", 0.05)


func _start_busy_settlement() -> void:
	var trees: Array[Vector2i] = [Vector2i(-4, 0), Vector2i(-4, 1), Vector2i(-5, 1), Vector2i(-5, 2),
			Vector2i(-3, 2)]
	game.with_forests(trees).with_deposit(MINE, &"ore").with_deposit(Vector2i(5, -3), &"coal")
	game.start().give({&"grain": 200, &"wood": 200, &"bar": 50, &"knowledge": 20})
	game.settlement.workforce.count = 0
	game.put(&"farm", Vector2i(2, 1), 3)
	game.plant([Vector2i(2, 2), Vector2i(3, 1), Vector2i(1, 2), Vector2i(4, 0), Vector2i(4, -1),
			Vector2i(1, 3), Vector2i(3, -1)])
	game.put(&"camp", Vector2i(-3, 1), 1)
	game.put(&"mine", MINE, 2)
	game.put(&"mine", Vector2i(5, -3), 1)
	game.put(&"hut", Vector2i(-1, 0))
	# More than the mines can supply, so its share of the ore matters.
	game.put(&"smith", Vector2i(0, 1), 3)
	for building in game.settlement.buildings.get_workplaces():
		building.level = 10


func _compare(loaded: World, when: String, tolerance: float) -> void:
	for id: StringName in game.data.catalog.resources:
		check_near(loaded.current.storage.get_amount(id), game.get_amount(id),
				"%s %s" % [id, when], tolerance)
	check_equal(loaded.current.buildings.to_save_data().size(),
			game.settlement.buildings.to_save_data().size(), "buildings " + when)
	check_equal(loaded.current.roads.roads.size(), game.settlement.roads.roads.size(),
			"roads " + when)
	check_equal(loaded.current.workforce.get_idle_count(),
			game.settlement.workforce.get_idle_count(), "idle workers " + when)
	check_equal(loaded.current.work_speed.get_skill(loaded.current.buildings.get_at(MINE)),
			game.settlement.work_speed.get_skill(game.settlement.buildings.get_at(MINE)),
			"work speed " + when)
	check_equal(loaded.current.map.revealed.size(), game.settlement.map.revealed.size(), "view " + when)


func test_work_lists_go_on_while_away() -> void:
	var results: Array[Array] = []
	for is_away: bool in [true, false]:
		var town := TestWorld.new()
		town.start()
		town.give({&"ore": 200, &"coal": 1000, &"grain": 1000, &"bar": 950})
		var smith := town.put(&"smith", Vector2i(1, 0), 2)
		town.settlement.production.set_work_list(smith, [
				town.data.catalog.recipes[&"smelt"], town.data.catalog.recipes[&"write"]])
		if is_away:
			TimeAway.apply(town.settlement, 600.0)
		else:
			TestWorld.advance(town.settlement, 600.0)
		results.append([town.get_amount(&"bar"), town.get_amount(&"knowledge")])
	check_equal(results[0][0], 1000.0, "bars until the stores are full")
	check_near(results[0][1], 140.0, "books in the time that is left", 3.0)
	check_near(results[0][1], results[1][1], "as many as while playing", 3.0)
