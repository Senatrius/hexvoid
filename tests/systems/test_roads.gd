extends TestCase

var rules := TransportRules.new()
var way: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0)]


func test_worn_hexes_become_road_and_fade_back() -> void:
	rules.road_wear = 3.0
	rules.road_fade_minutes = 1.0
	var roads := Roads.new([], rules)
	for i in 2:
		roads.wear(way)
	check(roads.roads.is_empty(), "two trips aren't enough")
	roads.wear(way)
	check_equal(roads.roads.size(), 2, "the third makes a road")
	for i in 24:
		roads.tick(5.0)
	check(roads.roads.is_empty(), "nobody came for two minutes")


func test_lasting_roads_never_fade() -> void:
	var roads := Roads.new(way, rules)
	roads.settle({}, 1e6)
	roads.tick(1e6)
	check_equal(roads.roads.size(), 2, "still there")


func test_time_away_wears_like_walking() -> void:
	rules.road_wear = 1e9
	rules.road_fade_minutes = 1.0
	var walked := Roads.new([], rules)
	var away := Roads.new([], rules)
	for i in 100:
		walked.tick(1.0)
		walked.wear(way)
	away.settle({way[0]: 1.0}, 100.0)
	check_near(away.get_wear(way[0]), walked.get_wear(way[0]), "wear", 1.0)


func test_roads_survive_saving() -> void:
	rules.road_wear = 2.0
	var roads := Roads.new([], rules)
	roads.tick(7.0)
	for i in 3:
		roads.wear(way)
	var loaded := Roads.new([], rules)
	loaded.load_save_data(roads.to_save_data())
	check_equal(loaded.roads, roads.roads, "roads")
	check_near(loaded.get_wear(way[0]), 3.0, "wear")
