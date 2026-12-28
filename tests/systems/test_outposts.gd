extends TestCase
## Outposts: where they can stand, what arrives at home, and what explorers get there.

const EAST := Vector2i(1, 0)
const FAR_EAST := Vector2i(2, 0)
const EDGE := Vector2i(3, 0)
const MINUTE := 60.0

var game := TestWorld.new(4)
var outposts: Outposts
var home: Settlement
var camp := OutpostDef.new()


func _init() -> void:
	game.data.add_regions()
	var rules := game.data.catalog.rules
	rules.outposts.discovery = game.data.catalog.discoveries[&"metal"]
	rules.outposts.cost_growth = 2.0
	rules.outposts.improve_growth = 2.0
	rules.outposts.improve_share = 0.5
	rules.outposts.wagon_load = 100.0
	rules.outposts.minutes_per_region = 5.0
	rules.outposts.least_load = 0.25
	rules.outposts.most_loads = 2.0
	rules.storage.base_capacity = 500.0
	rules.world.scout_reward = {}
	camp.id = &"camp_out_there"
	camp.regions = [game.data.catalog.regions[&"warm_land"]]
	camp.gathers = game.data.resource(&"ore")
	camp.per_minute = 10.0
	camp.workers = 2
	camp.cost = game.data.amounts({&"wood": 50})
	camp.improve_cost = game.data.amounts({&"wood": 20})
	game.data.catalog.add(camp)


func test_outposts_have_to_be_learnt() -> void:
	_start(false)
	check(not outposts.build(_region(EAST), game.world), "nobody knows how")
	_learn()
	check(outposts.build(_region(EAST), game.world), "now they do")
	check_equal(home.workforce.count, 4, "two went there")
	check_near(game.get_amount(&"wood"), 450.0, "paid")
	check_equal(outposts.get_cost(camp), game.data.amounts({&"wood": 100}), "the next costs more")


func test_not_every_region_is_right() -> void:
	_start()
	_region(FAR_EAST).is_scouted = false
	_region(EDGE).guard = GuardDef.new()
	check_equal(_get_obstacle(FAR_EAST), Outposts.Obstacle.UNKNOWN_LAND, "not scouted")
	check_equal(_get_obstacle(EDGE), Outposts.Obstacle.GUARDED, "guarded")
	check_equal(_get_obstacle(World.HOME), Outposts.Obstacle.TAKEN, "home")
	_region(EAST).kind = game.data.catalog.regions[&"cold_land"]
	check_equal(_get_obstacle(EAST), Outposts.Obstacle.NOTHING_TO_GATHER, "wrong land")
	_region(EAST).kind = game.data.catalog.regions[&"warm_land"]
	check(outposts.build(_region(EAST), game.world), "this one is")
	check_equal(_get_obstacle(EAST), Outposts.Obstacle.TAKEN, "only one each")


func test_builders_go_there_first() -> void:
	_start()
	outposts.build(_region(FAR_EAST), game.world)
	outposts.tick(game.world, 9 * MINUTE)
	check(not _outpost_in(FAR_EAST).is_built, "still on their way")
	check_near(_outpost_in(FAR_EAST).waiting, 0.0, "nobody gathers yet")
	outposts.tick(game.world, 1 * MINUTE)
	check(_outpost_in(FAR_EAST).is_built, "there")


func test_what_is_gathered_comes_home() -> void:
	_start()
	_build(EAST)
	outposts.tick(game.world, 2.5 * MINUTE)
	check_near(_outpost_in(EAST).cargo, 25.0, "worth a trip")
	outposts.tick(game.world, 4 * MINUTE)
	check_near(game.get_amount(&"ore"), 0.0, "on the way")
	outposts.tick(game.world, 1 * MINUTE)
	check_near(game.get_amount(&"ore"), 25.0, "home")
	outposts.tick(game.world, 6 * MINUTE)
	check_near(_outpost_in(EAST).cargo, 100.0, "gathered while the wagon was away")


func test_a_long_way_brings_less() -> void:
	_start()
	_build(EAST)
	_build(EDGE)
	check_near(outposts.get_delivered_per_minute(_outpost_in(EAST)), 10.0, "all of it")
	check_near(outposts.get_delivered_per_minute(_outpost_in(EDGE)), 100.0 / 30.0, "a load in 30 minutes")
	check_near(outposts.get_expected_per_minute(_region(FAR_EAST), World.HOME), 5.0, "in between")
	outposts.tick(game.world, 600 * MINUTE)
	check_near(_outpost_in(EDGE).waiting + _outpost_in(EDGE).cargo, 200.0, "no more than two loads wait", 101.0)


func test_long_steps_come_to_the_same_as_short_ones() -> void:
	_start()
	_build(FAR_EAST)
	var data := game.world.to_save_data().duplicate(true)
	for i in 1200:
		outposts.tick(game.world, 3.0)
	var again := World.from_save_data(data, game.data.catalog)
	again.outposts.tick(again, 3600.0)
	check_near(again.current.storage.get_amount(&"ore"), game.get_amount(&"ore"), "the same")


func test_improving_one_brings_more() -> void:
	_start()
	_build(EDGE)
	var before := outposts.get_delivered_per_minute(_outpost_in(EDGE))
	check(outposts.improve(_outpost_in(EDGE), home.storage), "improved")
	check_near(outposts.get_delivered_per_minute(_outpost_in(EDGE)), before * 1.5, "half as much again")
	check_equal(outposts.get_improve_cost(_outpost_in(EDGE)), game.data.amounts({&"wood": 40}), "dearer")


func test_some_improvements_are_milestones() -> void:
	var rules := game.data.catalog.rules.outposts
	rules.levels_per_milestone = 2
	rules.share_per_milestone = 1.0
	check_equal(rules.get_next_milestone(1), 2, "the next one")
	check_equal(rules.get_next_milestone(2), 4, "and the one after")
	check_near(rules.get_improvement(1), 1.5, "before it")
	check_near(rules.get_improvement(2), 3.0, "with it")
	check_near(rules.get_improvement(3), 3.5, "after it")


func test_some_only_stand_by_the_sea() -> void:
	_start()
	camp.only_by_sea = true
	check_equal(_get_obstacle(EAST), Outposts.Obstacle.NOTHING_TO_GATHER, "inland")
	_region(FAR_EAST).kind = game.data.catalog.regions[&"sea"]
	check_equal(_get_obstacle(EAST), Outposts.Obstacle.NONE, "on the coast")
	camp.only_by_sea = false


func test_a_kind_can_wait_for_its_own_discovery() -> void:
	_start()
	camp.discovery_req = [game.data.catalog.discoveries[&"steel"]]
	check_equal(_get_obstacle(EAST), Outposts.Obstacle.NOT_LEARNT, "not yet")
	check(not outposts.build(_region(EAST), game.world), "so nobody builds it")
	camp.discovery_req = []


func test_nobody_settles_where_an_outpost_is() -> void:
	_start()
	var rules := game.data.catalog.rules.world
	rules.settling_discovery = game.data.catalog.discoveries[&"metal"]
	var plan := ExpeditionPlan.new()
	plan.workers = 1
	check(game.world.expeditions.can_send(plan, _region(EAST), game.world), "before")
	_build(EAST)
	check(not game.world.expeditions.can_send(plan, _region(EAST), game.world), "after")


func test_explorers_rest_there() -> void:
	_start()
	var explorers := game.world.explorers
	var rules := game.data.catalog.rules.explorers
	rules.discovery = game.data.catalog.discoveries[&"metal"]
	rules.rations = 5
	rules.ration_cost = game.data.amounts({&"meat": 1})
	rules.minutes_per_ration = 1.0
	explorers.looks_around = false
	check(not explorers.can_send(1, EDGE, home), "3 there and 3 back is too far")
	_build(FAR_EAST)
	game.give({&"meat": 50})
	check(explorers.send(1, EDGE, home), "but not with a stop on the way back")
	check_near(game.get_amount(&"meat"), 45.0, "5 rations")
	explorers.tick(game.world, 2 * MINUTE)
	check_near(explorers.rations, 5.0, "full again")
	explorers.tick(game.world, 20 * MINUTE)
	check(not explorers.is_out(), "home")
	check(game.get_amount(&"meat") <= 50.0, "nobody gets rich from what outposts give")


func test_all_of_it_is_saved() -> void:
	_start()
	_build(EAST)
	outposts.build(_region(EDGE), game.world)
	outposts.improve(_outpost_in(EAST), home.storage)
	outposts.tick(game.world, 4 * MINUTE)
	var data := game.world.to_save_data()
	var again := World.from_save_data(data, game.data.catalog)
	check_equal(again.to_save_data().outposts, data.outposts, "the same")
	game.data.catalog.outposts.erase(camp.id)
	check(World.from_save_data(data, game.data.catalog).outposts.all.is_empty(),
			"kinds that no longer exist are left out")


func _start(is_known := true) -> void:
	game.start()
	outposts = game.world.outposts
	home = game.settlement
	home.workforce.count = 6
	game.give({&"wood": 500})
	for hex: Vector2i in [EAST, FAR_EAST, EDGE]:
		var region := _region(hex)
		region.kind = game.data.catalog.regions[&"warm_land"]
		region.is_scouted = true
		region.is_seen = true
		region.place = null
		region.guard = null
	if is_known:
		_learn()


func _learn() -> void:
	game.give({&"knowledge": 10})
	game.world.discoveries.make(game.data.catalog.discoveries[&"metal"], home.storage)


# Puts one there that is already finished.
func _build(hex: Vector2i) -> void:
	home.workforce.count += camp.workers
	home.storage.set_amount(&"wood", 500.0)
	check(outposts.build(_region(hex), game.world), "began")
	_outpost_in(hex).is_built = true
	_outpost_in(hex).journey = null
	home.storage.set_amount(&"wood", 500.0)


func _outpost_in(hex: Vector2i) -> Outpost:
	return outposts.get_at(hex)


func _region(hex: Vector2i) -> WorldRegion:
	return game.world.map.get_region(hex)


func _get_obstacle(hex: Vector2i) -> Outposts.Obstacle:
	return outposts.get_obstacle(_region(hex), game.world)
