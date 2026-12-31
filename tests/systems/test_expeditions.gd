extends TestCase
## Settlers and wagons: who and what can go, what it costs, and what happens when
## they arrive.

const EAST := Vector2i(1, 0)
const FAR_EAST := Vector2i(2, 0)
const HOUR := 3600.0

var game := TestWorld.new(4)
var expeditions: Expeditions
var plan := ExpeditionPlan.new()


func _init() -> void:
	game.data.add_regions()
	var rules := game.data.catalog.rules.world
	rules.settling_discovery = game.data.catalog.discoveries[&"metal"]
	rules.most_wagons = 3
	rules.most_settlers = 4
	game.data.catalog.rules.trade.wagon_load = 10.0
	rules.wagon_cost = game.data.amounts({&"wood": 2})
	rules.travel_food = game.data.amounts({&"meat": 1})
	rules.founding_cost = game.data.amounts({&"bar": 5})
	rules.settler_supplies = game.data.amounts({&"grain": 7})
	rules.expedition_minutes = 60.0


func test_settling_has_to_be_learnt() -> void:
	_start(false)
	plan.workers = 1
	check(not expeditions.send(plan, _region(EAST), game.world), "nobody knows how")
	_learn()
	check(expeditions.send(plan, _region(EAST), game.world), "now they do")


func test_settlers_found_a_settlement() -> void:
	_start()
	var news: Array[bool] = []
	expeditions.arrived.connect(func(_settlement: Settlement, is_new: bool) -> void:
		news.append(is_new))
	plan.workers = 2
	plan.change_wagons(_get(&"ore"), 2)
	check(expeditions.send(plan, _region(EAST), game.world), "on their way")
	check_equal(game.settlement.workforce.count, 4, "two of six are gone")
	check_near(game.get_amount(&"ore"), 80.0, "two wagons of ore")
	check_near(game.get_amount(&"wood"), 96.0, "two wagons")
	check_near(game.get_amount(&"meat"), 96.0, "food for four")
	check_near(game.get_amount(&"bar"), 95.0, "founding")
	expeditions.tick(game.world, 0.9 * HOUR)
	check(game.world.get_settlement(EAST) == null, "not there yet")
	expeditions.tick(game.world, 0.2 * HOUR)
	var settlement := game.world.get_settlement(EAST)
	check(settlement != null, "founded")
	check_equal(settlement.workforce.count, 2, "both are there")
	check_equal(settlement.workforce.get_idle_count(), 2, "and can start to work")
	check_near(settlement.storage.get_amount(&"ore"), 20.0, "with what they brought")
	check_near(settlement.storage.get_amount(&"grain"), 7.0, "and their own supplies")
	check(settlement.storage.known.has(&"bar"), "they know what there is at home")
	check_equal(news, [true], "told once")
	check_equal(game.world.current, game.settlement, "the player stays where they are")


func test_the_camp_starts_with_what_is_known() -> void:
	var better := BuildingDef.new()
	better.id = &"better_camp"
	better.pop_capacity = 9
	var best := BuildingDef.new()
	best.id = &"best_camp"
	best.discovery_req = [game.data.catalog.discoveries[&"steel"]]
	better.tier_upgrade = best
	for building: BuildingDef in [better, best]:
		game.data.catalog.add(building)
	game.data.catalog.rules.camp.tier_upgrade = better
	_start()
	var camp := _found(EAST).buildings
	check_equal(camp.get_at(camp.center).definition.id, &"better_camp", "one step up, not two")


func test_wagons_bring_goods_to_a_settlement() -> void:
	_start()
	var settlement := _found(EAST)
	var before := settlement.storage.get_amount(&"ore")
	plan.workers = 0
	check(not expeditions.can_send(plan, _region(EAST), game.world), "nothing to bring")
	plan.change_wagons(_get(&"ore"), 1)
	var bars := game.get_amount(&"bar")
	check(expeditions.send(plan, _region(EAST), game.world), "goods alone are enough")
	check_near(game.get_amount(&"bar"), bars, "nothing to found")
	expeditions.tick(game.world, HOUR)
	check_near(settlement.storage.get_amount(&"ore"), before + 10.0, "arrived")
	check_equal(game.world.settlements.size(), 2, "still two")


func test_more_than_the_camp_holds_is_kept() -> void:
	game.data.catalog.rules.trade.wagon_load = 50.0
	game.data.catalog.rules.storage.base_capacity = 60.0
	_start()
	plan.change_wagons(_get(&"ore"), 2)
	check_near(_found(EAST).storage.get_amount(&"ore"), 100.0, "all of it")


func test_only_idle_workers_can_go() -> void:
	_start()
	game.put(&"camp", Vector2i(0, 2), 0).worker_count = 5
	check(expeditions.can_add_worker(plan, game.settlement), "one is idle")
	plan.workers = 1
	check(not expeditions.can_add_worker(plan, game.settlement), "the others work")
	plan.workers = 2
	check(not expeditions.can_send(plan, _region(EAST), game.world), "even if asked")


func test_wagons_are_limited() -> void:
	_start()
	plan.workers = 1
	plan.change_wagons(_get(&"ore"), 3)
	check(not expeditions.can_add_wagon(plan, _get(&"coal"), game.settlement), "three at most")
	check(expeditions.can_send(plan, _region(EAST), game.world), "three can go")
	plan.change_wagons(_get(&"ore"), 1)
	check(not expeditions.can_send(plan, _region(EAST), game.world), "four can't")
	plan.change_wagons(_get(&"ore"), -4)
	check_equal(plan.get_wagon_count(), 0, "unloaded")


func test_nobody_settles_the_unknown() -> void:
	_start()
	plan.workers = 1
	_region(EAST).is_scouted = false
	check(not expeditions.can_send(plan, _region(EAST), game.world), "not scouted")
	check(not expeditions.can_send(plan, _region(World.HOME), game.world), "already there")
	_region(FAR_EAST).is_scouted = true
	for hex in HexMath.neighbors(World.HOME):
		_region(hex).kind = game.data.catalog.regions[&"sea"]
	check(not expeditions.can_send(plan, _region(FAR_EAST), game.world), "no way there")


func test_settlements_need_room_between_them() -> void:
	game.data.catalog.rules.world.settlement_distance = 2
	_start()
	plan.workers = 1
	check(not expeditions.can_send(plan, _region(EAST), game.world), "too close")
	_region(FAR_EAST).is_scouted = true
	check(expeditions.send(plan, _region(FAR_EAST), game.world), "far enough")
	expeditions.tick(game.world, 2.0 * HOUR)
	check(expeditions.can_send(plan, _region(FAR_EAST), game.world), "visits are always fine")


func test_one_expedition_at_a_time() -> void:
	_start()
	plan.workers = 1
	expeditions.send(plan, _region(EAST), game.world)
	check(not expeditions.can_send(plan, _region(Vector2i(-1, 0)), game.world), "one is out")


func test_expeditions_go_on_while_the_game_is_closed() -> void:
	_start()
	plan.workers = 2
	plan.change_wagons(_get(&"ore"), 1)
	expeditions.send(plan, _region(EAST), game.world)
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check(loaded.expeditions.journey != null, "still on their way")
	loaded.pass_time(2.0 * HOUR)
	var settlement := loaded.get_settlement(EAST)
	check(settlement != null, "arrived")
	check_equal(settlement.workforce.count, 2, "both")
	check_near(settlement.storage.get_amount(&"ore"), 10.0, "with their goods")
	var again := World.from_save_data(loaded.to_save_data(), game.data.catalog)
	check_equal(again.settlements.size(), 2, "saved")
	check_equal(again.get_settlement(EAST).workforce.count, 2, "with everyone in it")


func test_a_speciality_counts_in_its_region_only() -> void:
	var speciality := game.data.catalog.specialities[&"good_land"]
	speciality.modifiers = [TestData.modifier(ModifierDef.Stat.WORK_SPEED, 1.0, [&"farm"])]
	_start()
	var settlement := _found(EAST)
	var farm := game.data.building(&"farm")
	var stat := ModifierDef.Stat.WORK_SPEED
	check_near(settlement.modifiers.get_factor(stat, farm)
			/ game.settlement.modifiers.get_factor(stat, farm), 2.0, "twice as fast there")


func _start(does_know := true) -> void:
	expeditions = game.start().world.expeditions
	_region(EAST).is_scouted = true
	game.settlement.workforce.count = 6
	for id: StringName in [&"grain", &"wood", &"ore", &"coal", &"bar", &"meat"]:
		game.settlement.storage.set_amount(id, 100.0)
	if does_know:
		_learn()


func _learn() -> void:
	game.give({&"knowledge": 10})
	game.world.discoveries.make(
			game.data.catalog.rules.world.settling_discovery, game.settlement.storage)


# Sends what is planned, and at least one worker.
func _found(hex: Vector2i) -> Settlement:
	plan.workers = maxi(plan.workers, 1)
	expeditions.send(plan, _region(hex), game.world)
	expeditions.tick(game.world, HOUR)
	plan = ExpeditionPlan.new()
	return game.world.get_settlement(hex)


func _region(hex: Vector2i) -> WorldRegion:
	return game.world.map.get_region(hex)


func _get(id: StringName) -> ResourceDef:
	return game.data.resource(id)


func test_what_a_settlement_is_for_travels_along() -> void:
	var traders := CallingDef.new()
	traders.id = &"traders"
	game.data.catalog.add(traders)
	_start()
	plan.workers = 1
	check(not expeditions.can_send(plan, _region(EAST), game.world), "nobody knows what for")
	plan.calling = traders
	check(expeditions.send(plan, _region(EAST), game.world), "now they do")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	loaded.expeditions.tick(loaded, 2.0 * HOUR)
	check_equal(loaded.callings.get_calling(EAST), traders, "they still know on arrival")
