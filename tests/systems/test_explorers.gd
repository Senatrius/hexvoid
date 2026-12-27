extends TestCase
## Explorers: how far they get, what they find and that they always come home.

const EAST := Vector2i(1, 0)
const FAR_EAST := Vector2i(2, 0)
const EDGE := Vector2i(3, 0)
const WEST := Vector2i(-2, 0)
const MINUTE := 60.0

var game := TestWorld.new(4)
var explorers: Explorers
var town := PlaceDef.new()
var relic := PlaceDef.new()


func _init() -> void:
	game.data.add_regions()
	var rules := game.data.catalog.rules.explorers
	rules.discovery = game.data.catalog.discoveries[&"metal"]
	rules.rations = 8
	rules.ration_cost = game.data.amounts({&"meat": 1})
	rules.minutes_per_ration = 1.0
	rules.carry_share = 0.25
	rules.scouted_along_way = 0
	game.data.catalog.rules.world.scout_reward = {}
	game.data.catalog.rules.storage.base_capacity = 100.0
	town.id = &"town"
	town.goods = game.data.amounts({&"ore": 1})
	relic.id = &"relic"
	relic.modifiers = [TestData.modifier(ModifierDef.Stat.WORK_SPEED, 1.0)]
	# Put down by hand below.
	for place: PlaceDef in [town, relic]:
		place.min_distance = 40
		game.data.catalog.add(place)


func test_exploring_has_to_be_learnt() -> void:
	_start(false)
	check(not explorers.send(2, EAST, game.settlement), "nobody knows how")
	_learn()
	check(explorers.send(2, EAST, game.settlement), "now they do")


func test_they_take_rations_and_bring_back_the_rest() -> void:
	_start()
	explorers.looks_around = false
	explorers.send(2, FAR_EAST, game.settlement)
	check_near(game.get_amount(&"meat"), 84.0, "8 rations for each of 2")
	check_equal(game.settlement.workforce.count, 4, "two of six are gone")
	explorers.tick(game.world, 1.5 * MINUTE)
	check_equal(explorers.position, EAST, "one step")
	check_near(explorers.rations, 7.0, "one ration")
	check_near(explorers.get_step_progress(), 0.5, "halfway through the next")
	explorers.tick(game.world, 10 * MINUTE)
	check(not explorers.is_out(), "home")
	check_equal(game.settlement.workforce.count, 6, "everyone")
	check_near(game.get_amount(&"meat"), 92.0, "4 rations each were left")


func test_they_never_go_too_far() -> void:
	_start()
	check_equal(explorers.get_needed_rations(EDGE, World.HOME), 6, "there and back")
	game.data.catalog.rules.explorers.rations = 5
	check(not explorers.can_send(1, EDGE, game.settlement), "not enough")
	check(explorers.can_send(1, FAR_EAST, game.settlement), "that is fine")
	for hex: Vector2i in game.world.map.regions:
		game.world.map.regions[hex].is_scouted = false
	explorers.send(1, EAST, game.settlement)
	var steps := 0
	while explorers.is_out() and steps < 100:
		explorers.tick(game.world, MINUTE)
		check(explorers.rations >= 0.0, "never without food")
		steps += 1
	check(steps > 3 and steps < 100, "looked around and came home")


func test_harsh_land_takes_more() -> void:
	_start()
	_region(EAST).kind = game.data.catalog.regions[&"sea"]
	check(explorers.get_needed_rations(EAST, World.HOME) < 0, "no boats")
	_region(EAST).kind = game.data.catalog.regions[&"warm_land"].duplicate()
	_region(EAST).kind.travel_cost = 3
	check_equal(explorers.get_needed_rations(EAST, World.HOME), 3 + 1, "3 to get in, 1 to get out")
	var way := game.world.map.get_cheapest_way(World.HOME, FAR_EAST, false)
	check(not way.has(EAST), "they walk around it")
	check_equal(explorers.get_needed_rations(FAR_EAST, World.HOME), 6, "three steps each way")


func test_more_explorers_carry_more() -> void:
	_start()
	_put(town, EAST)
	explorers.looks_around = false
	explorers.send(1, EAST, game.settlement)
	explorers.tick(game.world, 10 * MINUTE)
	check_near(game.get_amount(&"ore"), 25.0, "a quarter")
	check_near(_region(EAST).place_left, 0.75, "the rest is still there")
	explorers.send(4, EAST, game.settlement)
	explorers.tick(game.world, 10 * MINUTE)
	check_near(game.get_amount(&"ore"), 100.0, "all of it")
	check(not _region(EAST).has_finds(), "empty")


func test_they_go_on_by_themselves() -> void:
	_start()
	_put(town, WEST)
	_put(relic, EAST)
	var news: Array[PlaceDef] = []
	explorers.found.connect(func(place: PlaceDef) -> void: news.append(place))
	explorers.send(4, EAST, game.settlement)
	explorers.tick(game.world, 60 * MINUTE)
	check_equal(news, [relic, town], "both")
	check(not explorers.is_out(), "and home again")


func test_a_relic_counts_everywhere_once_it_is_home() -> void:
	_start()
	_put(relic, FAR_EAST)
	explorers.looks_around = false
	explorers.send(1, FAR_EAST, game.settlement)
	explorers.tick(game.world, 2.5 * MINUTE)
	check_equal(explorers.finds.relics, [relic], "found")
	var speed := func(world: World) -> float:
		return world.current.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED)
	var before: float = speed.call(game.world)
	explorers.tick(game.world, 10 * MINUTE)
	check_near(speed.call(game.world), before * 2.0, "everyone twice as fast")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_near(speed.call(loaded), before * 2.0, "also after loading")
	check_equal(loaded.relics, [relic], "still theirs")


func test_new_orders_on_the_way() -> void:
	game.data.catalog.rules.explorers.rations = 7
	_start()
	explorers.send(1, FAR_EAST, game.settlement)
	explorers.tick(game.world, MINUTE)
	check(explorers.go_to(Vector2i(1, 1)), "somewhere else")
	check_equal(explorers.way.back(), Vector2i(1, 1), "heading there")
	check(not explorers.go_to(Vector2i(-3, 0)), "too far with what they have left")
	explorers.go_home()
	explorers.tick(game.world, 2 * MINUTE)
	check(not explorers.is_out(), "home at once")


func test_exploring_goes_on_while_the_game_is_closed() -> void:
	_start()
	_put(town, FAR_EAST)
	explorers.send(4, FAR_EAST, game.settlement)
	explorers.tick(game.world, 2.5 * MINUTE)
	var data := game.world.to_save_data()
	var loaded := World.from_save_data(data, game.data.catalog)
	check_equal(loaded.to_save_data().explorers, data.explorers, "saved as they were")
	check_equal(loaded.map.to_save_data(), game.world.map.to_save_data(), "and what is left there")
	loaded.pass_time(60 * MINUTE)
	check(not loaded.explorers.is_out(), "home")
	check_near(loaded.current.storage.get_amount(&"ore"), 100.0, "with what they found")


func test_a_warm_relic_thaws_the_ground() -> void:
	_start()
	var map := game.settlement.map
	map.terrain.climates = [TerrainMap.Climate.FREEZING]
	map.terrain.soil[EAST] = TerrainMap.Soil.FROZEN
	check_equal(map.get_climate(EAST), TerrainMap.Climate.FREEZING, "freezing")
	game.world.bonuses.set_source(Bonuses.Source.RELIC, &"heart",
			[TestData.modifier(ModifierDef.Stat.THAW, 1.0)])
	check_equal(map.get_climate(EAST), TerrainMap.Climate.COLD, "only cold")
	check_equal(map.get_soil(EAST), TerrainMap.Soil.POOR, "and soil to farm")


func test_sure_wins_are_fought_without_the_player() -> void:
	_start()
	_put(town, EAST)
	_guard(EAST, 3.0)
	explorers.looks_around = false
	explorers.send(4, EAST, game.settlement)
	explorers.tick(game.world, 30 * MINUTE)
	check(not explorers.is_out(), "home")
	check(_region(EAST).guard == null, "beaten")
	check_near(game.get_amount(&"ore"), 100.0, "with what they fought for")


func test_they_wait_when_it_is_not_sure() -> void:
	_start()
	_put(town, EAST)
	_guard(EAST, 4.5)
	explorers.send(4, EAST, game.settlement)
	explorers.tick(game.world, 60 * MINUTE)
	check(explorers.is_waiting and explorers.fight == null, "for the player")
	check_equal(explorers.position, EAST, "right there")
	check_near(explorers.rations, 7.0, "without using anything up")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check(loaded.explorers.is_waiting, "also after loading")
	explorers.attack()
	explorers.tick(game.world, 5.0)
	check(explorers.fight != null, "fighting")
	check(not explorers.go_to(FAR_EAST), "nobody runs away")
	var data := game.world.to_save_data()
	check_equal(World.from_save_data(data, game.data.catalog).to_save_data().explorers,
			data.explorers, "a fight is saved too")
	explorers.tick(game.world, 2 * MINUTE)
	check(explorers.is_returning or not explorers.is_out(), "lost, so they go home")
	check(_region(EAST).guard_strength < 4.0, "but the guards are weaker")
	explorers.tick(game.world, 60 * MINUTE)
	check_equal(game.settlement.workforce.count, 6, "nobody died")


func test_by_themselves_they_avoid_strong_guards() -> void:
	_start()
	_put(town, FAR_EAST)
	_guard(FAR_EAST, 50.0)
	explorers.send(4, WEST, game.settlement)
	explorers.tick(game.world, 60 * MINUTE)
	check(not explorers.is_out(), "home")
	check(_region(FAR_EAST).has_finds(), "nobody went there")


func test_weapons_make_them_stronger_and_come_back() -> void:
	game.data.resource(&"bar").arms_strength = 3.0
	game.data.resource(&"coal").arms_strength = 2.0
	_start()
	game.give({&"bar": 2, &"coal": 10})
	var arms := explorers.pick_arms(3, game.settlement.storage)
	check_equal(arms, game.data.amounts({&"bar": 2, &"coal": 1}), "the best first")
	check_near(explorers.get_strength(3, arms), 8.0, "3 + 3 + 2")
	explorers.looks_around = false
	explorers.send(3, EAST, game.settlement)
	check_near(game.get_amount(&"bar"), 0.0, "taken along")
	check_near(explorers.get_party_strength(), 8.0, "in their hands")
	explorers.tick(game.world, 60 * MINUTE)
	check_near(game.get_amount(&"bar"), 2.0, "back home")
	check_near(game.get_amount(&"coal"), 10.0, "all of them")


func test_armour_is_worn_with_any_weapon() -> void:
	game.data.resource(&"bar").arms_strength = 3.0
	game.data.resource(&"coal").armour_strength = 1.5
	_start()
	game.give({&"bar": 1, &"coal": 2})
	var gear := explorers.pick_arms(3, game.settlement.storage)
	check_equal(gear, game.data.amounts({&"bar": 1, &"coal": 2}), "one of each for everyone")
	check_near(explorers.get_strength(3, gear), 8.0, "3 bare hands, a weapon, two armours")


func _guard(hex: Vector2i, strength: float) -> void:
	var guard := GuardDef.new()
	guard.id = &"wolves"
	game.data.catalog.add(guard)
	_region(hex).guard = guard
	_region(hex).guard_strength = strength


func _start(does_know := true) -> void:
	explorers = game.start().world.explorers
	game.settlement.workforce.count = 6
	game.settlement.storage.set_amount(&"meat", 100.0)
	for region: WorldRegion in game.world.map.regions.values():
		region.is_scouted = true
	if does_know:
		_learn()


func _learn() -> void:
	game.give({&"knowledge": 10})
	game.world.discoveries.make(
			game.data.catalog.rules.explorers.discovery, game.settlement.storage)


func _put(place: PlaceDef, hex: Vector2i) -> void:
	_region(hex).place = place
	_region(hex).place_left = 1.0


func _region(hex: Vector2i) -> WorldRegion:
	return game.world.map.get_region(hex)
