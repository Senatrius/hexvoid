extends TestCase
## Wonders: ruins that lie on the land of a settlement, and what they do once restored.

const SITE := Vector2i(-4, 0)
const PIT := Vector2i(4, 0)

var game := TestWorld.new()
var wonder := game.data.add_wonder()
var projects: Projects


func test_a_ruin_is_restored_like_a_great_project() -> void:
	wonder.modifiers = [TestData.modifier(ModifierDef.Stat.WORK_SPEED, 1.0)]
	var project := game.data.add_project()
	_start()
	check(not projects.get_available().has(wonder), "nobody can start one")
	check(projects.is_available(project), "but it doesn't keep others from starting")
	check(not game.settlement.construction.sites.is_free(SITE), "nothing else fits there")
	check_near(_get_factor(ModifierDef.Stat.WORK_SPEED), 1.0, "worth nothing yet")
	_restore()
	check(projects.is_finished(wonder), "restored")
	check_near(_get_factor(ModifierDef.Stat.WORK_SPEED), 2.0, "counts everywhere")


func test_both_a_project_and_a_ruin_get_what_no_longer_fits() -> void:
	var project := game.data.add_project()
	_start()
	projects.start(project, Vector2i(-4, 2), game.settlement)
	var wood := game.data.resource(&"wood")
	check_near(projects.get_missing_in(World.HOME, wood), 20.0, "10 each")
	check_near(projects.deliver_in(World.HOME, wood, 15.0), 15.0, "all of it")
	check_equal(projects.current.stage, 1, "the project comes first")
	check_near(projects.get_at(World.HOME, SITE).get_missing(wood), 5.0, "then the ruin")
	check_near(projects.deliver_in(Vector2i(5, 5), wood, 15.0), 0.0, "not from elsewhere")


func test_ruins_and_restored_ones_are_saved() -> void:
	wonder.modifiers = [TestData.modifier(ModifierDef.Stat.WORK_SPEED, 1.0)]
	_start()
	projects.deliver_in(World.HOME, game.data.resource(&"wood"), 4.0)
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_near(loaded.projects.get_at(World.HOME, SITE).get_progress(), 0.4, "in between")
	check(loaded.projects.current == null, "isn't a great project")
	_restore()
	loaded = World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check(loaded.projects.is_finished(wonder), "restored")
	check_near(loaded.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED), 2.0, "still counts")


func test_some_are_worth_more_with_every_settlement() -> void:
	wonder.modifiers = [TestData.modifier(ModifierDef.Stat.WORK_SPEED, 0.05)]
	wonder.counts_settlements = true
	_start()
	_restore()
	check_near(_get_factor(ModifierDef.Stat.WORK_SPEED), 1.05, "one")
	projects.count_settlements(3)
	check_near(_get_factor(ModifierDef.Stat.WORK_SPEED), 1.15, "three")


func test_settlers_find_the_ruin_on_their_land() -> void:
	game.data.add_regions()
	game.data.catalog.rules.world.region_size = 1500
	_start()
	for other: WorldRegion in game.world.map.regions.values():
		other.wonder = null
	var region := game.world.map.get_region(Vector2i(2, 0))
	region.wonder = wonder
	var settlement := game.world.settle(region.hex, World.HOME)
	var sites := game.world.projects.get_sites_in(region.hex)
	check_equal(sites.size(), 1, "there it is")
	check(sites[0].get_hexes().all(func(hex: Vector2i) -> bool:
			return settlement.map.revealed.has(hex)), "in sight")
	check(HexMath.distance(sites[0].position, settlement.buildings.center)
			>= WonderGround.MIN_DISTANCE, "not in the way")


func test_worlds_from_before_wonders_get_them() -> void:
	game.data.add_regions()
	game.data.catalog.rules.world.radius = 8
	_start()
	var data := game.world.map.to_save_data()
	for region: Dictionary in data.regions:
		region.erase("wonder")
	var loaded := WorldMap.from_save_data(data, game.data.catalog)
	check_equal(loaded.regions.values().filter(func(region: WorldRegion) -> bool:
		return region.wonder == wonder).size(), 1, "one")


# --- What they can do ---

func test_more_comes_out_of_the_same_work() -> void:
	game.with_deposit(PIT, &"ore")
	_start()
	var mine := game.put(&"mine", PIT, 2)
	_give(ModifierDef.Stat.OUTPUT, 0.5)
	check_near(game.settlement.mining.get_output_per_minute(mine)[
			game.data.resource(&"ore")], 18.0, "half as much again")


func test_ore_turns_up_in_mines_once_it_is_known() -> void:
	game.data.resource(&"coal").tags = [ResourceDef.Tags.ORE, ResourceDef.Tags.PRECIOUS]
	game.with_deposit(PIT, &"ore")
	_start()
	var mine := game.put(&"mine", PIT, 2)
	_give(ModifierDef.Stat.PRECIOUS_FINDS, 0.5)
	var coal := game.data.resource(&"coal")
	check(not game.settlement.mining.get_output_per_minute(mine).has(coal), "unknown so far")
	game.settlement.storage.known[&"coal"] = true
	check_near(game.settlement.mining.get_output_per_minute(mine)[coal], 6.0, "half as much")
	TestWorld.advance(game.settlement.mining, 50.0)
	check_near(game.settlement.stores.get_amount(PIT, coal), 5.0, "with ten pieces of ore")


func test_workshops_save_fuel_but_nothing_else() -> void:
	_start()
	var coal := game.data.resource(&"coal")
	coal.tags = [ResourceDef.Tags.FUEL]
	var ore := game.data.resource(&"ore")
	var smelter := BuildingDef.new()
	smelter.id = &"smelter"
	var goods: Dictionary[ResourceDef, float] = {coal: 4.0, ore: 2.0}
	_give(ModifierDef.Stat.FUEL_USE, -0.5)
	var saved := game.settlement.modifiers.save_fuel(goods, smelter, PIT)
	check_near(saved[coal], 2.0, "half the coal")
	check_near(saved[ore], 2.0, "all the ore")
	check_near(goods[coal], 4.0, "the recipe itself stays as it is")


func test_everyone_learns_in_passing() -> void:
	_start()
	game.settlement.workforce.count = 6
	_give(ModifierDef.Stat.WORKER_KNOWLEDGE, 1.0)
	check_near(game.settlement.steady_income.get_per_minute()[
			game.data.resource(&"knowledge")], 6.0, "one each")


func test_boats_are_faster_than_walking() -> void:
	game.with_water([Vector2i(2, 0)])
	_start()
	var ways := game.settlement.ways
	game.put(&"hut", Vector2i(3, 0))
	check(not ways.has_boats(), "none yet")
	var cost := ways._get_water_cost()
	_give(ModifierDef.Stat.RIVER_SPEED, 0.5)
	check(ways.has_boats(), "boats")
	check(ways._get_water_cost() < cost, "faster than wading")
	check_near(ways._get_water_cost(), 1.0 / ways._get_road_speed() / 1.5, "and than a road")


func test_buildings_start_with_a_level() -> void:
	game.with_deposit(PIT, &"ore")
	game.data.building(&"mine").level_price = 10.0
	_start()
	var mine := game.put(&"mine", PIT)
	var hut := game.put(&"hut", Vector2i(1, 0))
	_give(ModifierDef.Stat.START_LEVEL, 10.0)
	check_equal(mine.level, 10, "those that stand already")
	check_equal(hut.level, 0, "only where levels are bought")
	_give(ModifierDef.Stat.START_LEVEL, 5.0)
	check_equal(mine.level, 10, "never lower")


func test_a_bazaar_has_room_for_travellers() -> void:
	wonder.stalls = 3
	_start()
	check_equal(TravellerVisits.get_stall_count(game.world), 0, "not in a ruin")
	_restore()
	check_equal(TravellerVisits.get_stall_count(game.world), 3, "restored")


func test_better_deals_and_busier_skies() -> void:
	_start()
	var trader := TravellerDef.new()
	var usual := game.world.visits.get_price_factor(trader, "Ann")
	_give(ModifierDef.Stat.TRADE_PRICE, -0.25)
	check_near(game.world.visits.get_price_factor(trader, "Ann"), usual * 0.75, "a quarter less")
	_give(ModifierDef.Stat.SKY_EVENTS, 1.0)
	game.world.sky.seconds_to_next = 0.0
	var rules := game.data.catalog.rules.sky
	for i in 20:
		check(game.world.sky._pick_seconds_between() <= rules.max_minutes * 30.0,
				"twice as often")


func _start() -> void:
	game.start()
	projects = game.world.projects
	projects.add_ruin(wonder, SITE, game.settlement)


func _restore() -> void:
	projects.deliver(projects.get_at(World.HOME, SITE), game.data.resource(&"wood"), 10.0)


func _give(stat: ModifierDef.Stat, amount: float) -> void:
	game.world.bonuses.set_source(Bonuses.Source.WONDER, &"test",
			[TestData.modifier(stat, amount)] as Array[ModifierDef])


func _get_factor(stat: ModifierDef.Stat) -> float:
	return game.settlement.modifiers.get_factor(stat, game.data.building(&"farm"), SITE)
