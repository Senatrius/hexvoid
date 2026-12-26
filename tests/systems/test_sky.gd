extends TestCase

const Kind := SkyEventDef.Kind

var game := TestWorld.new()
var sky: SkyWatch


func test_nothing_is_seen_without_someone_watching() -> void:
	_add(Kind.CATCH)
	_start()
	sky.tick(game.world, 10000.0)
	check(sky.current == null, "nobody looks up")
	_watch(1.0)
	sky.tick(game.world, 10000.0)
	check(sky.current != null, "a star")
	sky.tick(game.world, 10000.0)
	check(sky.current == null, "gone again")
	check_equal(game.get_amount(&"knowledge"), 0.0, "and nothing gained or lost")


func test_a_star_can_be_caught_once() -> void:
	var star := _add(Kind.CATCH)
	star.reward = {game.data.resource(&"knowledge"): 0.05}
	_start()
	_watch(2.0)
	check(not sky.catch_star(game.world), "nothing there")
	sky.start(star, game.world)
	check(sky.catch_star(game.world), "caught")
	check_equal(game.get_amount(&"knowledge"), 100.0, "a twentieth of the cap, twice")
	check(not sky.catch_star(game.world), "only once")


func test_pieces_of_a_shower_are_picked_up_one_by_one() -> void:
	var shower := _add(Kind.SHOWER)
	shower.pieces = 3
	shower.reward = {game.data.resource(&"ore"): 0.01}
	_start()
	_watch(1.0)
	sky.start(shower, game.world)
	check_equal(sky.pieces.size(), 3, "three pieces")
	check(not sky.collect(TestWorld.CAMP, game.world), "never on the camp")
	for hex: Vector2i in sky.pieces.keys():
		check(game.settlement.map.revealed.has(hex), "in sight")
		check(sky.collect(hex, game.world), "picked up")
	check_equal(game.get_amount(&"ore"), 30.0, "10 each")
	check(sky.current == null, "the last one ends it")


func test_lasting_events_change_things_until_they_end() -> void:
	var eclipse := _add(Kind.LASTING)
	eclipse.modifiers = [TestData.modifier(ModifierDef.Stat.WORK_SPEED, 1.0, [&"smith"])]
	_start()
	_watch(2.0)
	var smith := game.put(&"smith", Vector2i(1, 0), 1)
	sky.start(eclipse, game.world)
	check_near(game.settlement.work_speed.get_skill(smith), 2.0, "during it")
	sky.tick(game.world, 101.0)
	check(sky.current != null, "lasts twice as long with a better view")
	sky.tick(game.world, 100.0)
	check_near(game.settlement.work_speed.get_skill(smith), 1.0, "afterwards")
	sky.start(eclipse, game.world)
	game.world.pass_time(5.0)
	check_near(game.settlement.work_speed.get_skill(smith), 1.0, "over after a break")


func test_a_comet_makes_discoveries_cheaper() -> void:
	var comet := _add(Kind.LASTING)
	comet.modifiers = [TestData.modifier(ModifierDef.Stat.DISCOVERY_PRICE, -0.5)]
	_start()
	game.give({&"knowledge": 5})
	var metal := game.data.catalog.discoveries[&"metal"]
	check(not game.world.discoveries.can_make(metal, game.settlement.storage), "10 is too much")
	sky.start(comet, game.world)
	check(game.world.discoveries.make(metal, game.settlement.storage), "5 is enough")
	check_equal(game.get_amount(&"knowledge"), 0.0, "paid")


func _start() -> void:
	sky = game.start().world.sky


func _watch(power: float) -> void:
	game.data.building(&"cabin").sky_power = power
	game.put(&"cabin", Vector2i(-1, 0))


func _add(kind: SkyEventDef.Kind) -> SkyEventDef:
	var event := SkyEventDef.new()
	event.id = "event%d" % kind
	event.kind = kind
	event.seconds = 100.0
	game.data.catalog.add(event)
	return event
