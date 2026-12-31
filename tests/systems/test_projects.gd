extends TestCase

const SITE := Vector2i(-3, 0)

var game := TestWorld.new()
var projects: Projects
var wonder := game.data.add_project()


func test_every_hex_has_to_be_free() -> void:
	game.with_forests([SITE])
	_start()
	check(not projects.can_place(wonder, Vector2i(-1, 0), game.settlement), "over the camp")
	check(projects.start(wonder, SITE, game.settlement), "trees don't matter")
	check(not game.settlement.land.has_forest(SITE), "cleared")
	check_equal(game.get_amount(&"wood"), 4.0, "the wood is kept")
	for hex: Vector2i in [SITE, SITE + Vector2i(1, 0)]:
		check(projects.get_at(World.HOME, hex) != null, "covered")
		check(not game.settlement.construction.sites.is_free(hex), "nothing else fits")


func test_only_one_at_a_time_and_each_only_once() -> void:
	_start()
	projects.start(wonder, SITE, game.settlement)
	check(not projects.is_available(wonder), "being built")
	_finish()
	check(projects.current == null, "finished")
	check(not projects.is_available(wonder), "stands already")
	check(projects.get_at(World.HOME, SITE).is_finished(), "still there")


func test_a_project_opens_a_building() -> void:
	game.data.building(&"barn").needs_project = wonder
	_start()
	var construction := game.settlement.construction
	game.give({&"wood": 100})
	check(not construction.is_known(game.data.building(&"barn")), "not yet")
	projects.start(wonder, SITE, game.settlement)
	check(not construction.is_known(game.data.building(&"barn")), "not while it is built")
	_finish()
	check(construction.is_known(game.data.building(&"barn")), "now")


func test_a_project_opens_a_discovery() -> void:
	var metal := game.data.catalog.discoveries[&"metal"]
	metal.needs_project = wonder
	_start()
	var discoveries := game.world.discoveries
	game.give({&"knowledge": 10})
	check(not discoveries.is_available(metal), "not yet")
	projects.start(wonder, SITE, game.settlement)
	check(not discoveries.make(metal, game.settlement.storage), "not while it is built")
	_finish()
	check(discoveries.make(metal, game.settlement.storage), "now")


func test_a_single_stage_can_be_enough_for_a_discovery() -> void:
	var metal := game.data.catalog.discoveries[&"metal"]
	metal.needs_project = wonder
	metal.needs_stages = 1
	_start()
	var discoveries := game.world.discoveries
	projects.start(wonder, SITE, game.settlement)
	check(not discoveries.is_available(metal), "nothing is done yet")
	projects.deliver(projects.current, game.data.resource(&"wood"), 10.0)
	check_equal(projects.get_finished_stages(wonder), 1, "the first stage is")
	check(discoveries.is_available(metal), "now")
	_finish()
	check(discoveries.is_available(metal), "and once it stands")


func test_an_aqueduct_starts_at_water_and_brings_it_along() -> void:
	wonder.carries_water = true
	game.with_water([SITE + Vector2i(-1, 0)])
	_start()
	check(not projects.can_place(wonder, Vector2i(-1, 2), game.settlement), "no water there")
	check(projects.start(wonder, SITE, game.settlement), "at the shore")
	check(not game.settlement.map.has_water(SITE + Vector2i(1, 0)), "dry while it is built")
	_finish()
	check(game.settlement.map.has_water(SITE + Vector2i(1, 0)), "water at the other end")
	check(game.settlement.map.is_watered(SITE + Vector2i(2, 0)), "and next to it")


func test_every_building_sees_further_with_a_bonus_for_it() -> void:
	wonder.modifiers = [TestData.modifier(ModifierDef.Stat.SIGHT, 2.0)]
	game.data.catalog.rules.exploration.camp_sight = 5
	_start()
	game.put(&"hut", Vector2i(3, 0))
	projects.start(wonder, SITE, game.settlement)
	check(not game.settlement.map.revealed.has(Vector2i(7, 0)), "too far")
	_finish()
	check(game.settlement.map.revealed.has(Vector2i(7, 0)), "two hexes more, at once")
	check(game.settlement.map.revealed.has(Vector2i(0, 7)), "from the camp too")
	check(not game.settlement.map.revealed.has(Vector2i(0, 8)), "but no further")


func test_deliveries_go_stage_by_stage() -> void:
	_start()
	game.give({&"wood": 100, &"grain": 100, &"ore": 3})
	projects.start(wonder, SITE, game.settlement)
	projects.deliver_from(game.settlement.storage, projects.current, 0.05)
	check_equal(game.get_amount(&"wood"), 95.0, "a twentieth of the stock")
	check_near(projects.current.get_progress(), 0.25, "half of the first of two stages")
	projects.deliver_from(game.settlement.storage, projects.current)
	check_equal(game.get_amount(&"wood"), 90.0, "no more than it needs")
	check_equal(game.get_amount(&"grain"), 100.0, "the next stage waits for the next delivery")
	projects.deliver_from(game.settlement.storage, projects.current)
	check_equal(game.get_amount(&"grain"), 80.0, "grain is complete")
	check_equal(game.get_amount(&"ore"), 0.0, "all the ore there was")
	check_near(projects.current.get_progress(), 0.5 + (1.0 + 0.6) / 4.0, "nearly")


func test_what_no_longer_fits_goes_to_the_site() -> void:
	_start()
	var storage := game.settlement.storage
	var wood := game.data.resource(&"wood")
	storage.set_amount(&"wood", 998.0)
	check_equal(storage.store(wood, 5.0), 2.0, "the rest is lost without a site")
	projects.start(wonder, SITE, game.settlement)
	check_equal(storage.get_room(wood), 10.0, "room for what it needs")
	check_equal(storage.store(wood, 5.0), 5.0, "nothing is lost")
	check_equal(projects.get_missing_in(World.HOME, wood), 5.0, "half is there")
	game.world.pass_time(1.0)
	check_equal(storage.get_amount(&"wood"), 1000.0, "the stock stays full")


func test_a_finished_one_changes_the_world_for_good() -> void:
	_start()
	var farm := game.put(&"farm", Vector2i(1, 0))
	projects.start(wonder, SITE, game.settlement)
	check_near(game.settlement.work_speed.get_skill(farm), 1.0, "not yet")
	_finish()
	check_near(game.settlement.work_speed.get_skill(farm), 2.0, "twice as fast")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_near(loaded.current.work_speed.get_skill(
			loaded.current.buildings.get_at(Vector2i(1, 0))), 2.0, "after loading, too")
	check(loaded.current.map.project_hexes.has(SITE), "and it still covers its land")


func test_an_unfinished_one_is_saved_or_given_up() -> void:
	_start()
	game.give({&"wood": 10, &"grain": 10})
	projects.start(wonder, SITE, game.settlement)
	projects.deliver_from(game.settlement.storage, projects.current)
	projects.deliver_from(game.settlement.storage, projects.current)
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_near(loaded.projects.current.get_progress(), projects.current.get_progress(), "saved")
	projects.abandon(game.settlement.storage)
	check_equal(game.get_amount(&"wood"), 2.0, "a fifth of the first stage")
	check_equal(game.get_amount(&"grain"), 2.0, "and of the second")
	check(game.settlement.construction.sites.is_free(SITE), "the land is free again")
	check(projects.is_available(wonder), "for another try")


func test_carriers_walk_around_it() -> void:
	_start()
	game.put(&"farm", Vector2i(-6, 0))
	var before := game.settlement.ways.get_way_to_camp(Vector2i(-6, 0)).seconds
	projects.start(wonder, SITE, game.settlement)
	var way := game.settlement.ways.get_way_to_camp(Vector2i(-6, 0))
	check(not way.hexes.has(SITE), "not through it")
	check(way.seconds > before, "which takes longer")


func _start() -> void:
	projects = game.start().world.projects


func _finish() -> void:
	game.give({&"wood": 10, &"grain": 20, &"ore": 5})
	var site := projects.current
	projects.deliver_from(game.settlement.storage, site)
	projects.deliver_from(game.settlement.storage, site)
