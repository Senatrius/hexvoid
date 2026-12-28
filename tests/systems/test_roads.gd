extends TestCase

var rules := TransportRules.new()
var way: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0)]
# Over both hexes once, and the step between them.
var once := Traffic.new()


func _init() -> void:
	for hex in way:
		once.hexes[hex] = 1.0
	once.steps[Traffic.get_step(way[0], way[1])] = 1.0


func test_worn_hexes_become_road_and_fade_back() -> void:
	rules.road_wear = 3.0
	rules.road_fade_minutes = 1.0
	var roads := Roads.new([], rules)
	for i in 2:
		roads.wear(once)
	check(roads.roads.is_empty(), "two trips aren't enough")
	roads.wear(once)
	check_equal(roads.roads.size(), 2, "the third makes a road")
	check_equal(roads.steps.size(), 1, "along the way they went")
	for i in 24:
		roads.tick(5.0)
	check(roads.roads.is_empty() and roads.steps.is_empty(), "nobody came for two minutes")


func test_lasting_roads_never_fade() -> void:
	var roads := Roads.new(way, rules)
	roads.settle(Traffic.new(), 1e6)
	roads.tick(1e6)
	check_equal(roads.roads.size(), 2, "still there")
	check_equal(roads.steps.size(), 1, "in one piece")


func test_time_away_wears_like_walking() -> void:
	rules.road_wear = 1e9
	rules.road_fade_minutes = 1.0
	var walked := Roads.new([], rules)
	var away := Roads.new([], rules)
	for i in 100:
		walked.tick(1.0)
		walked.wear(once)
	away.settle(once, 100.0)
	check_near(away.get_wear(way[0]), walked.get_wear(way[0]), "wear", 1.0)


func test_roads_survive_saving() -> void:
	rules.road_wear = 2.0
	var roads := Roads.new([], rules)
	roads.tick(7.0)
	for i in 3:
		roads.wear(once)
	var loaded := Roads.new([], rules)
	loaded.load_save_data(roads.to_save_data())
	check_equal(loaded.roads, roads.roads, "roads")
	check_equal(loaded.steps, roads.steps, "steps")
	check_near(loaded.get_wear(way[0]), 3.0, "wear")


func test_a_step_is_the_same_both_ways() -> void:
	check_equal(Traffic.get_step(way[0], way[1]), Traffic.get_step(way[1], way[0]), "one name")
	check_equal(Traffic.get_step_ends(Traffic.get_step(way[1], way[0])), way, "and back again")


func test_saves_without_steps_still_load() -> void:
	rules.road_wear = 1.0
	var roads := Roads.new([], rules)
	roads.wear(once)
	var data := roads.to_save_data()
	data.erase("steps")
	data.erase("step_wear")
	var loaded := Roads.new([], rules)
	loaded.load_save_data(data)
	check_equal(loaded.roads.size(), 2, "just as fast as before")
	loaded.wear(once)
	check_equal(loaded.steps.size(), 1, "and drawn once someone walks there")


func test_roads_only_lead_where_carriers_go() -> void:
	var game := TestWorld.new()
	game.data.catalog.rules.transport.road_wear = 1.0
	game.start()
	var far := Vector2i(5, 0)
	var idle := Vector2i(3, 1)
	game.put(&"farm", far)
	game.put(&"farm", idle)
	var settlement := game.settlement
	settlement.stores.add(far, game.data.amounts({&"grain": 10}))
	TestWorld.advance(settlement.carriers, 60.0)
	var walked := settlement.ways.get_way_to_camp(far).hexes
	check_equal(settlement.roads.steps.size(), walked.size() - 1, "one way, no branches")
	for step: Vector4i in settlement.roads.steps:
		check(not Traffic.get_step_ends(step).has(idle), "nobody went to the idle farm")
