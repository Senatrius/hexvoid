extends TestCase
## What is built on the map of the world, the wagons that supply it, and the World road.

const FAR := Vector2i(3, 0)
const SITE := Vector2i(0, 1)
const MINUTE := 60.0

var game := TestWorld.new(4)
var tower := game.data.add_megaproject()
var road := game.data.add_world_road()
var megaprojects: Megaprojects
var home: Settlement
var far: Settlement


func _init() -> void:
	game.data.add_regions()
	var rules := game.data.catalog.rules.trade
	rules.trade_discovery = game.data.catalog.discoveries[&"metal"]
	rules.wagon_load = 10.0
	rules.minutes_per_region = 10.0
	rules.road_speed = 5
	rules.kept_share = 0.2
	rules.least_load = 0.25
	game.data.catalog.rules.storage.base_capacity = 100.0


# --- Where and when ---

func test_it_needs_free_land_and_wagons() -> void:
	_start(false)
	check(not megaprojects.start(tower, SITE, game.world), "nobody trades yet")
	_learn()
	check_equal(megaprojects.get_obstacle(tower, Vector2i(-1, 0), game.world),
			Megaprojects.Obstacle.TAKEN, "it would stand on home")
	_region(SITE).is_scouted = false
	check_equal(megaprojects.get_obstacle(tower, SITE, game.world),
			Megaprojects.Obstacle.UNKNOWN_LAND, "not scouted")
	_region(SITE).is_scouted = true
	check(megaprojects.start(tower, SITE, game.world), "now it can begin")
	check(not megaprojects.start(tower, Vector2i(0, 2), game.world), "only once")
	check(game.world.expeditions.get_way(World.HOME, _region(SITE)).is_empty(), "nobody settles there")


func test_some_need_another_first() -> void:
	tower.needs = [road]
	_start()
	check(not megaprojects.can_start(tower, SITE, game.world), "the road comes first")


# --- Supplies ---

func test_wagons_bring_what_no_longer_fits() -> void:
	_start()
	megaprojects.start(tower, SITE, game.world)
	var line := megaprojects.get_line(World.HOME)
	var wood := _get(&"wood")
	home.storage.set_amount(&"wood", 100.0)
	check_near(home.storage.store(wood, 5.0), 0.0, "no wagons, no yard")
	check(megaprojects.add_wagon(line), "a wagon")
	check_near(home.storage.get_room(wood), 10.0, "what the site needs")
	check_near(home.storage.store(wood, 50.0), 10.0, "and not more than that")
	megaprojects.tick(game.world, 1.0)
	check_near(Amounts.total(line.cargo), 10.0, "on the way")
	check_near(home.storage.get_amount(&"wood"), 100.0, "the stores stay full")
	megaprojects.tick(game.world, 10.0 * MINUTE)
	check(megaprojects.get_current().parts[0].is_finished(), "one part done")
	check_near(_get_factor(), 1.5, "which counts at once")


func test_the_stores_are_used_if_the_player_wants() -> void:
	_start()
	megaprojects.start(tower, SITE, game.world)
	var line := megaprojects.get_line(World.HOME)
	megaprojects.add_wagon(line)
	home.storage.set_amount(&"grain", 0.0)
	home.storage.set_amount(&"wood", 80.0)
	megaprojects.tick(game.world, MINUTE)
	check(line.journey == null, "only what doesn't fit")
	line.kept_share = 0.75
	megaprojects.tick(game.world, MINUTE)
	check_near(home.storage.get_amount(&"wood"), 75.0, "down to three quarters")
	check_near(line.cargo[_get(&"wood")], 5.0, "half a load is worth it")


func test_wagons_wait_for_enough() -> void:
	_start()
	megaprojects.start(tower, SITE, game.world)
	var line := megaprojects.get_line(World.HOME)
	for i in 4:
		megaprojects.add_wagon(line)
	home.storage.set_amount(&"grain", 0.0)
	home.storage.set_amount(&"wood", 100.0)
	home.storage.store(_get(&"wood"), 6.0)
	megaprojects.tick(game.world, MINUTE)
	check(line.journey == null, "6 of 40 isn't worth the trip")
	home.storage.store(_get(&"wood"), 4.0)
	megaprojects.tick(game.world, MINUTE)
	check(line.journey != null, "a quarter is")


func test_two_settlements_never_send_too_much() -> void:
	_start()
	megaprojects.start(tower, SITE, game.world)
	for settlement: Settlement in [home, far]:
		megaprojects.add_wagon(megaprojects.get_line(settlement.region))
		settlement.storage.set_amount(&"wood", 100.0)
		settlement.storage.store(_get(&"wood"), 7.0)
	check_near(megaprojects.get_line(FAR).yard[_get(&"wood")], 3.0, "only what is missing")


func test_finishing_gives_everything_and_loses_nothing() -> void:
	_start()
	megaprojects.start(tower, SITE, game.world)
	var line := megaprojects.get_line(World.HOME)
	megaprojects.add_wagon(line)
	line.kept_share = 0.25
	home.storage.set_amount(&"wood", 100.0)
	home.storage.set_amount(&"grain", 100.0)
	megaprojects.tick(game.world, 300.0 * MINUTE)
	check(megaprojects.is_finished(tower), "done")
	check_near(_get_factor(), 4.0, "both parts and the whole")
	check_near(home.storage.get_amount(&"wood"), 90.0, "no more than it took")
	check_near(home.storage.get_amount(&"grain"), 80.0, "of anything")
	check(line.journey == null and line.cargo.is_empty(), "the wagons are home")
	megaprojects.remove_wagon(line)
	check_equal(game.world.trade.get_free_wagons(), 4, "and free again")


func test_wagons_are_shared_with_trade() -> void:
	_start()
	megaprojects.start(tower, SITE, game.world)
	for i in 4:
		megaprojects.add_wagon(megaprojects.get_line(World.HOME))
	check(not megaprojects.add_wagon(megaprojects.get_line(FAR)), "there are only four")
	check_equal(game.world.trade.get_free_wagons(), 0, "none for trade")


func test_another_can_wait() -> void:
	_start()
	megaprojects.start(tower, SITE, game.world)
	megaprojects.get_current().deliver(_get(&"wood"), 4.0)
	megaprojects.start_road(road, World.HOME, FAR, game.world)
	check_equal(megaprojects.get_current().definition, road, "the newest first")
	megaprojects.work_on(megaprojects.sites[1])
	check_near(megaprojects.get_current().get_missing(_get(&"wood")), 6.0, "nothing is lost")


func test_each_multiplies_by_itself() -> void:
	_start()
	for id: StringName in [&"a", &"b"]:
		game.world.bonuses.set_source(Bonuses.Source.MEGAPROJECT, id,
				[TestData.modifier(ModifierDef.Stat.WORK_SPEED, 1.0)] as Array[ModifierDef])
	check_near(_get_factor(), 4.0, "twice two")


# --- The road ---

func test_a_road_is_built_region_by_region() -> void:
	_start()
	var usual := megaprojects._ways.get_seconds(_way(), 10.0)
	check(megaprojects.start_road(road, World.HOME, FAR, game.world), "begun")
	check_equal(megaprojects.get_current().parts.size(), 2, "the two regions between")
	megaprojects.add_wagon(megaprojects.get_line(World.HOME))
	megaprojects.get_line(World.HOME).kept_share = 0.25
	home.storage.set_amount(&"ore", 100.0)
	megaprojects.tick(game.world, 11.0 * MINUTE)
	check_near(megaprojects._ways.get_seconds(_way(), 10.0), usual * (2.0 + 0.2) / 3.0,
			"the first piece helps already")
	check(not megaprojects.is_finished(road), "but it leads nowhere yet")
	megaprojects.tick(game.world, 200.0 * MINUTE)
	check(megaprojects.is_finished(road), "joins both")
	check_near(megaprojects._ways.get_seconds(_way(), 10.0), usual / 5.0, "five times as fast")
	check_near(game.world.wagons.get_load(_get(&"ore")), 50.0, "and five times as much")
	check(not megaprojects.can_start_road(road, World.HOME, FAR, game.world), "nothing left")


func test_a_new_road_uses_the_old_one() -> void:
	_start()
	for x in 4:
		game.world.map.paved[Vector2i(x, 0)] = true
	var near := _found(Vector2i(2, 1))
	check_equal(megaprojects.plan_road(road, World.HOME, near.region).size(), 1,
			"only the way to where it passes")
	check(megaprojects.start_road(road, World.HOME, near.region, game.world), "begun")


func test_joined_settlements_help_each_other() -> void:
	_start()
	home.storage.set_amount(&"ore", 100.0)
	far.storage.known[&"ore"] = true
	game.world.road_trade.tick(game.world, 30.0)
	check(game.world.trade.routes.is_empty(), "not without a road")
	for x in 4:
		game.world.map.paved[Vector2i(x, 0)] = true
	game.world.road_trade.is_on = false
	game.world.road_trade.tick(game.world, 30.0)
	check(game.world.trade.routes.is_empty(), "nor if the player doesn't want it")
	game.world.road_trade.is_on = true
	game.world.road_trade.tick(game.world, 30.0)
	check_equal(game.world.trade.count_automatic(), 4, "40 ore take all wagons")
	check_equal(game.world.trade.get_free_wagons(), 4, "which the player can still have")
	check(game.world.trade.get_set_up().is_empty(), "no route of the player")
	game.world.trade.tick(game.world, 60.0 * MINUTE)
	check_near(far.storage.get_amount(&"ore"), 40.0, "brought over")
	check(game.world.trade.routes.is_empty(), "and that was all")


func test_all_of_it_is_saved_and_goes_on_while_closed() -> void:
	_start()
	megaprojects.start_road(road, World.HOME, FAR, game.world)
	var line := megaprojects.get_line(World.HOME)
	megaprojects.add_wagon(line)
	line.kept_share = 0.5
	home.storage.set_amount(&"ore", 100.0)
	megaprojects.tick(game.world, 12.0 * MINUTE)
	var data := game.world.to_save_data()
	var loaded := World.from_save_data(data, game.data.catalog)
	check_equal(loaded.to_save_data().megaprojects, data.megaprojects, "as it was")
	check_equal(loaded.trade.get_free_wagons(), 3, "with its wagon")
	loaded.pass_time(6.0 * 60.0 * MINUTE)
	check(loaded.megaprojects.is_finished(loaded.catalog.megaprojects[&"road"]), "finished")
	loaded = World.from_save_data(loaded.to_save_data(), game.data.catalog)
	check_near(loaded.wagons.get_load(_get(&"ore")), 50.0, "still counts")
	check(loaded.map.is_road_between(Vector2i(2, 0), FAR), "the road is still there")


# --- In the panel ---

## Errors in there only show in the log, so this looks at what comes after them.
func test_panels_show_every_state() -> void:
	_start()
	var box := MegaprojectBox.new()
	var settling := ExpeditionBox.new()
	box.refresh(game.world, null)
	check(box.count_offers() > 0, "something to start")
	megaprojects.start(tower, SITE, game.world)
	megaprojects.add_wagon(megaprojects.get_line(World.HOME))
	megaprojects.start_road(road, World.HOME, FAR, game.world)
	box.refresh(game.world, _region(FAR))
	check(box.share_choice.selected == 0 and not box.wagons_row.add_button.disabled, "supplies")
	settling.refresh(game.world, _region(FAR))
	check(not settling.is_choosing_purpose(), "people there have a purpose already")
	box.free()
	settling.free()


# --- The World tree ---

func test_fertile_land_grows_everything() -> void:
	_start()
	var map := home.map
	var field := game.data.tile(&"field")
	field.allowed_climate = []
	field.climate_growth = {TerrainMap.Climate.TEMPERATE: 0.5}
	check(map.get_obstacle(field, Vector2i(1, 1)) != TileDef.Obstacle.NONE, "nothing grows")
	game.world.bonuses.set_source(Bonuses.Source.MEGAPROJECT, &"tree",
			[TestData.modifier(ModifierDef.Stat.FERTILE, 1.0)] as Array[ModifierDef])
	check_equal(map.get_obstacle(field, Vector2i(1, 1)), TileDef.Obstacle.NONE, "now it does")
	check_near(map.get_land_growth(field, Vector2i(1, 1)), 1.0, "at normal speed")
	var forest := TileDef.new()
	forest.origin = TileDef.Origin.FORESTS
	check(not forest.can_be_planted(true), "what has no price can't be planted")
	forest.cost = game.data.amounts({&"wood": 1})
	check(forest.can_be_planted(true) and not forest.can_be_planted(false), "forests can")


func _start(does_know := true) -> void:
	home = game.start().settlement
	megaprojects = game.world.megaprojects
	for region: WorldRegion in game.world.map.regions.values():
		region.is_scouted = true
	far = _found(FAR)
	game.world.wagons.count = 4
	if does_know:
		_learn()


func _found(hex: Vector2i) -> Settlement:
	var there := TestWorld.new(4)
	return game.world.found_settlement(hex, there.terrain, there.layout)


func _learn() -> void:
	game.give({&"knowledge": 10, &"grain": 100})
	game.world.discoveries.make(
			game.data.catalog.rules.trade.trade_discovery, home.storage)


func _way() -> Array[Vector2i]:
	return megaprojects._ways.get_way(World.HOME, FAR)


func _get_factor() -> float:
	return game.world.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED)


func _region(hex: Vector2i) -> WorldRegion:
	return game.world.map.get_region(hex)


func _get(id: StringName) -> ResourceDef:
	return game.data.resource(id)
