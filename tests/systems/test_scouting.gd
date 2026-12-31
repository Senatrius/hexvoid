extends TestCase
## Scouts: when they can leave, what they cost, how long they take, what they find.

const EAST := Vector2i(1, 0)
const FAR_EAST := Vector2i(2, 0)
const WEST := Vector2i(-1, 0)
const MINUTE := 60.0
const HOUR := 3600.0

var game := TestWorld.new(4)
var scouting: Scouting


func _init() -> void:
	game.data.add_regions()


func test_nobody_leaves_before_the_map_and_the_gate() -> void:
	var rules := game.data.catalog.rules.world
	rules.map_discovery = game.data.catalog.discoveries[&"metal"]
	rules.gate = game.data.add_project()
	_start()
	check(not scouting.is_map_known(), "nothing known of the world")
	game.give({&"knowledge": 10})
	game.world.discoveries.make(rules.map_discovery, game.settlement.storage)
	check(scouting.is_map_known(), "the map is known")
	check(not scouting.send(_region(EAST), game.settlement), "but there is no gate")
	game.world.projects.start(rules.gate, Vector2i(-3, 0), game.settlement)
	game.give({&"wood": 10, &"grain": 20, &"ore": 5})
	for i in 2:
		game.world.projects.deliver_from(game.settlement.storage, game.world.projects.current)
	check(scouting.send(_region(EAST), game.settlement), "there is now")


func test_every_stage_of_the_gate_lets_scouts_go_further() -> void:
	var rules := game.data.catalog.rules.world
	rules.gate = game.data.add_project()
	rules.scouting_distances = [1]
	_start()
	var projects := game.world.projects
	projects.start(rules.gate, Vector2i(-3, 0), game.settlement)
	check(not scouting.can_send(_region(EAST), game.settlement), "nothing is done yet")
	check(scouting.get_targets(World.HOME).is_empty(), "nowhere to go")
	projects.deliver(projects.current, game.data.resource(&"wood"), 10.0)
	check(scouting.can_send(_region(EAST), game.settlement), "next to home")
	check(not scouting.can_send(_region(FAR_EAST), game.settlement), "but no further")
	check(not scouting.get_targets(World.HOME).has(FAR_EAST), "that is no target")
	check(not scouting.is_gate_open(), "nobody else can leave")
	for cost: Dictionary in [{&"grain": 20.0}, {&"ore": 5.0}]:
		for id: StringName in cost:
			projects.deliver(projects.current, game.data.resource(id), cost[id])
	check(scouting.can_send(_region(FAR_EAST), game.settlement), "anywhere once it stands")


func test_scouts_take_food_and_come_back_with_news() -> void:
	_start()
	var news: Array[WorldRegion] = []
	scouting.returned.connect(func(region: WorldRegion, _count: int) -> void:
		news.append(region))
	var grain := game.get_amount(&"grain")
	scouting.send(_region(EAST), game.settlement)
	check_near(game.get_amount(&"grain"), grain - 10.0, "food")
	scouting.tick(game.world, 9 * MINUTE)
	check(not _region(EAST).is_scouted, "still away")
	check_near(scouting.journey.get_progress(), 0.9, "nearly back")
	scouting.tick(game.world, 2 * MINUTE)
	check(_region(EAST).is_scouted, "back")
	check_equal(news, [_region(EAST)], "told once")
	check_near(game.get_amount(&"knowledge"), 5.0, "knowledge")
	check(not scouting.can_send(_region(EAST), game.settlement), "nothing left to find")


func test_one_party_at_a_time() -> void:
	_start()
	scouting.send(_region(EAST), game.settlement)
	check(not scouting.can_send(_region(WEST), game.settlement), "somebody is out")
	scouting.tick(game.world, 11 * MINUTE)
	check(scouting.can_send(_region(WEST), game.settlement), "they are back")


func test_scouts_need_enough_food() -> void:
	_start()
	game.settlement.storage.pay(game.data.amounts({&"grain": game.get_amount(&"grain")}))
	check(not scouting.send(_region(EAST), game.settlement), "hungry")
	check(scouting.target == null, "nobody left")


func test_further_takes_longer_and_costs_more() -> void:
	_start()
	_region(FAR_EAST).is_seen = false
	check(not scouting.can_send(_region(FAR_EAST), game.settlement), "nobody can see it")
	_region(FAR_EAST).is_seen = true
	scouting.send(_region(FAR_EAST), game.settlement)
	check_near(scouting.journey.seconds_total, 20 * MINUTE, "twice as long")
	check_near(game.get_amount(&"grain"), 80.0, "twice the food")


func test_scouts_look_around_on_the_way() -> void:
	var rules := game.data.catalog.rules.world
	rules.scouted_around_target = 1
	_start()
	check_equal(scouting.get_targets(World.HOME).get(FAR_EAST), 2, "two steps")
	scouting.send(_region(FAR_EAST), game.settlement)
	scouting.tick(game.world, 30 * MINUTE)
	check(_region(EAST).is_scouted, "what they passed")
	check(_region(Vector2i(3, 0)).is_scouted, "and what lies beyond")
	check(not _region(WEST).is_scouted, "not the other side of home")
	check(not scouting.get_targets(World.HOME).has(FAR_EAST), "no need to go there again")
	# The target and its six neighbours, all of it land. One of them was on the way.
	check_near(game.get_amount(&"knowledge"), 7 * 5.0, "for all of it")


func test_boats_cross_the_sea_and_are_faster() -> void:
	var rules := game.data.catalog.rules.world
	rules.boat_discovery = game.data.catalog.discoveries[&"metal"]
	rules.boat_speed = 2.0
	_start()
	for hex in HexMath.neighbors(World.HOME):
		_region(hex).kind = game.data.catalog.regions[&"sea"]
	check(not scouting.can_send(_region(EAST), game.settlement), "nothing to find at sea")
	check(not scouting.can_send(_region(FAR_EAST), game.settlement), "no boats")
	game.give({&"knowledge": 10})
	game.world.discoveries.make(rules.boat_discovery, game.settlement.storage)
	check(scouting.send(_region(FAR_EAST), game.settlement), "with boats")
	check_near(scouting.journey.seconds_total, 10 * MINUTE, "twice as fast")


func test_scouts_travel_while_the_game_is_closed() -> void:
	_start()
	scouting.send(_region(EAST), game.settlement)
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_equal(loaded.scouting.target.hex, EAST, "still on their way")
	check_equal(loaded.scouting.journey.way, scouting.journey.way, "the same way")
	loaded.pass_time(HOUR)
	check(loaded.map.get_region(EAST).is_scouted, "back")
	check(loaded.scouting.target == null, "and free to leave again")


func test_the_world_is_saved() -> void:
	_start()
	_region(EAST).is_scouted = true
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_equal(loaded.map.to_save_data(), game.world.map.to_save_data(), "the same world")


func test_saves_from_before_get_a_world() -> void:
	_start()
	var data := game.world.to_save_data()
	data.erase("world_map")
	data.erase("scouting")
	var loaded := World.from_save_data(data, game.data.catalog)
	check_equal(loaded.map.regions.size(), game.world.map.regions.size(), "a new world")


func _start() -> void:
	scouting = game.start().world.scouting
	game.give({&"grain": 100 - game.get_amount(&"grain")})


func _region(hex: Vector2i) -> WorldRegion:
	return game.world.map.get_region(hex)
