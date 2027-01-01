extends TestCase
## What finished megaprojects change for the whole world: open waters, a map without
## secrets, shared stores, and bonuses that count everywhere.

const EAST := Vector2i(3, 0)
const SOUTH := Vector2i(0, 3)
const MINUTE := 60.0

var game := TestWorld.new(4)
var tower := game.data.add_megaproject()
var home: Settlement
var east: Settlement
var south: Settlement


func _init() -> void:
	game.data.add_regions()
	var rules := game.data.catalog.rules
	rules.trade.trade_discovery = game.data.catalog.discoveries[&"metal"]
	rules.trade.wagon_load = 10.0
	rules.trade.minutes_per_region = 10.0
	rules.trade.road_speed = 5
	rules.storage.base_capacity = 100.0


func test_the_sky_tower_shows_the_world() -> void:
	tower.reveals_world = true
	_start()
	_region(Vector2i(0, -3)).is_scouted = false
	_finish()
	check(_region(Vector2i(0, -3)).is_scouted, "every corner of it")


func test_open_waters_are_roads() -> void:
	tower.opens_waters = true
	_start()
	for x in 4:
		_region(Vector2i(x, 0)).has_river = true
	check(not game.world.map.get_joined(World.HOME).has(EAST), "only rivers so far")
	_finish()
	check(game.world.map.get_joined(World.HOME).has(EAST), "joined by rivers")
	check(not game.world.map.get_joined(World.HOME).has(SOUTH), "but not without one")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check(loaded.map.are_waters_open, "still so after loading")


func test_joined_settlements_share_their_stores() -> void:
	tower.unites_settlements = true
	_start()
	_pave_east()
	home.storage.set_amount(&"ore", 80.0)
	east.storage.set_amount(&"ore", 30.0)
	south.storage.set_amount(&"ore", 5.0)
	_finish()
	var ore := _get(&"ore")
	check_near(east.storage.get_amount(&"ore"), 110.0, "both together")
	check_near(east.storage.get_capacity(ore), 200.0, "and as much room")
	check_near(south.storage.get_amount(&"ore"), 5.0, "no road leads there")
	check(east.storage.pay({ore: 100.0} as Dictionary[ResourceDef, float]), "more than it ever had")
	check_near(home.storage.get_amount(&"ore"), 10.0, "gone everywhere")
	check_near(home.storage.store(ore, 500.0), 190.0, "up to what both hold")


func test_shared_stores_are_saved_once() -> void:
	tower.unites_settlements = true
	_start()
	_pave_east()
	home.storage.set_amount(&"ore", 80.0)
	east.storage.set_amount(&"ore", 30.0)
	_finish()
	var loaded := game.world
	for i in 2:
		loaded = World.from_save_data(loaded.to_save_data(), game.data.catalog)
	check_near(loaded.get_settlement(EAST).storage.get_amount(&"ore"), 110.0, "not doubled")
	check_near(loaded.get_settlement(World.HOME).storage.get_amount(&"ore"), 110.0, "nor lost")


func test_a_new_settlement_joins_in() -> void:
	tower.unites_settlements = true
	_start()
	_pave_east()
	_finish()
	home.storage.set_amount(&"ore", 50.0)
	for y in 4:
		game.world.map.paved[Vector2i(0, y)] = true
	game.world.tick(0.05)
	check_near(south.storage.get_amount(&"ore"), 50.0, "as soon as a road leads there")
	check_near(south.storage.get_capacity(_get(&"ore")), 300.0, "three stores")


func test_wagons_stop_between_shared_stores() -> void:
	tower.unites_settlements = true
	_start()
	_pave_east()
	game.world.wagons.count = 2
	var trade := game.world.trade
	check(trade.open(World.HOME, EAST, _get(&"ore")), "a route")
	_finish()
	home.storage.set_amount(&"ore", 190.0)
	game.world.tick(1.0)
	check(trade.routes[0].journey == null, "nothing to carry")
	check_equal(trade.get_status(trade.routes[0], game.world), TradeRoutes.Status.SHARED, "says so")


func test_strengths_count_everywhere_and_weaknesses_stay() -> void:
	tower.unites_settlements = true
	tower.modifiers = []
	for part in tower.parts:
		part.modifiers = []
	var calling := CallingDef.new()
	calling.id = &"smiths"
	calling.wagon_share = 0.5
	calling.modifiers = [TestData.modifier(ModifierDef.Stat.WORK_SPEED, 1.0),
			TestData.modifier(ModifierDef.Stat.GROWTH_SPEED, -0.15),
			TestData.modifier(ModifierDef.Stat.BUILD_PRICE, -0.9)]
	game.data.catalog.add(calling)
	_start()
	check(game.world.callings.take_up(calling, east), "smiths in the east")
	_finish()
	check_near(_factor(south, ModifierDef.Stat.WORK_SPEED), 2.0, "good at it in the south too")
	check_near(_factor(south, ModifierDef.Stat.BUILD_PRICE), 0.1, "and as cheap")
	check_near(_factor(south, ModifierDef.Stat.GROWTH_SPEED), 1.0, "without the weakness")
	check_near(_factor(east, ModifierDef.Stat.WORK_SPEED), 2.0, "not twice where it is from")
	check_near(_factor(east, ModifierDef.Stat.GROWTH_SPEED), 0.85, "which keeps its weakness")
	check_near(game.world.callings.get_wagon_factor(World.HOME, SOUTH), 1.5, "wagons too")


func test_workshops_can_do_without_fuel() -> void:
	_start()
	_get(&"coal").tags = [ResourceDef.Tags.FUEL]
	game.world.bonuses.set_source(Bonuses.Source.MEGAPROJECT, &"forge",
			[TestData.modifier(ModifierDef.Stat.FUEL_USE, -1.0)] as Array[ModifierDef])
	var smelter := BuildingDef.new()
	smelter.id = &"smelter"
	var goods: Dictionary[ResourceDef, float] = {_get(&"coal"): 4.0, _get(&"ore"): 2.0}
	check_equal(home.modifiers.save_fuel(goods, smelter, Vector2i.ZERO).keys(), [_get(&"ore")],
			"not even asked for")


func test_wagons_and_income_can_get_faster() -> void:
	_start()
	var ways := game.world.megaprojects._ways
	var way := ways.get_way(World.HOME, EAST)
	var before := ways.get_seconds(way, 10.0)
	game.data.building(&"hut").income = game.data.amounts({&"knowledge": 3})
	game.put(&"hut", Vector2i(1, 0))
	game.world.bonuses.set_source(Bonuses.Source.MEGAPROJECT, &"canal",
			[TestData.modifier(ModifierDef.Stat.WAGON_SPEED, 2.0),
			TestData.modifier(ModifierDef.Stat.STEADY_INCOME, 4.0)] as Array[ModifierDef])
	check_near(ways.get_seconds(way, 10.0), before / 3.0, "a third of the time")
	check_near(home.steady_income.get_per_minute()[_get(&"knowledge")], 15.0, "five times")


func test_some_have_to_be_by_the_sea() -> void:
	tower.only_by_sea = true
	_start()
	var at := Vector2i(0, -2)
	check_equal(game.world.megaprojects.get_obstacle(tower, at, game.world),
			Megaprojects.Obstacle.INLAND, "no sea anywhere")
	_region(Vector2i(0, -3)).kind = game.data.catalog.regions[&"sea"]
	check_equal(game.world.megaprojects.get_obstacle(tower, at, game.world),
			Megaprojects.Obstacle.NONE, "on the coast")


func _start() -> void:
	home = game.start().settlement
	for region: WorldRegion in game.world.map.regions.values():
		region.is_scouted = true
		region.has_river = false
	east = _found(EAST)
	south = _found(SOUTH)
	game.give({&"knowledge": 10, &"grain": 100})
	game.world.discoveries.make(
			game.data.catalog.rules.trade.trade_discovery, home.storage)


func _found(hex: Vector2i) -> Settlement:
	var there := TestWorld.new(4)
	return game.world.found_settlement(hex, there.terrain, there.layout)


func _pave_east() -> void:
	for x in 4:
		game.world.map.paved[Vector2i(x, 0)] = true


# Everything is there at once.
func _finish() -> void:
	var megaprojects := game.world.megaprojects
	megaprojects.start(tower, Vector2i(0, -2), game.world)
	var site := megaprojects.get_current()
	for resource in site.get_all_missing():
		site.deliver(resource, 1000.0)
	megaprojects._on_part_finished(site, game.world)
	game.world.union.update(game.world)


func _factor(settlement: Settlement, stat: ModifierDef.Stat) -> float:
	return settlement.modifiers.get_factor(stat)


func _region(hex: Vector2i) -> WorldRegion:
	return game.world.map.get_region(hex)


func _get(id: StringName) -> ResourceDef:
	return game.data.resource(id)
