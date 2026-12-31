extends TestCase
## Two settlements in one world: what they share, and what stays with each.

const NORTH := Vector2i(0, -1)
const LAKE := Vector2i(2, 0)

var game := TestWorld.new()
var home: Settlement
var north: Settlement


func test_each_has_its_own_land() -> void:
	_start()
	check(home.map != north.map, "two maps")
	home.map.reveal_around(TestWorld.CAMP, 8)
	check(not north.map.revealed.has(Vector2i(0, 8)), "seen in one only")
	check_equal(home.map.get_climate(TestWorld.CAMP), TerrainMap.Climate.TEMPERATE, "mild here")
	check_equal(north.map.get_climate(TestWorld.CAMP), TerrainMap.Climate.FREEZING, "cold there")
	check(north.map.is_ice(LAKE) and not home.map.is_ice(LAKE), "each has its own lake")
	home.buildings.build(game.data.building(&"hut"), Vector2i(1, 0))
	check(north.buildings.get_at(Vector2i(1, 0)) == null, "and buildings")


func test_what_was_learnt_counts_in_both() -> void:
	_start()
	var farm := game.data.building(&"farm")
	var modifier := TestData.modifier(ModifierDef.Stat.WORK_SPEED, 0.5)
	modifier.climates = [TerrainMap.Climate.FREEZING]
	game.world.bonuses.set_source(Bonuses.Source.DISCOVERY, &"a", [
			TestData.modifier(ModifierDef.Stat.WORK_SPEED, 1.0), modifier])
	check_near(home.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED, farm, TestWorld.CAMP), 2.0,
			"at home")
	check_near(north.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED, farm, TestWorld.CAMP), 2.5,
			"by the climate of each")


func test_both_go_on_working() -> void:
	_start()
	for settlement: Settlement in [home, north]:
		settlement.storage.add(&"grain", 100.0)
		settlement.buildings.build(game.data.building(&"hut"), Vector2i(1, 0))
	game.data.building(&"hut").upkeep = game.data.amounts({&"grain": 60})
	TestWorld.advance(game.world, 10.0)
	check(home.storage.get_amount(&"grain") < 95.0, "at home")
	check(north.storage.get_amount(&"grain") < 95.0, "and where nobody looks")
	game.world.pass_time(20.0)
	check(north.storage.get_amount(&"grain") < 75.0, "also while the game is closed")


func test_a_project_belongs_to_one_place() -> void:
	var wonder := game.data.add_project()
	_start()
	var projects := game.world.projects
	var site := Vector2i(-2, 0)
	check(projects.start(wonder, site, north), "started in the north")
	check(north.map.project_hexes.has(site), "covers land there")
	check(not home.map.project_hexes.has(site), "but not at home")
	check(projects.get_at(NORTH, site) != null and projects.get_at(World.HOME, site) == null,
			"found there only")
	home.storage.add(&"wood", 50.0)
	check(not projects.deliver_from(home.storage, projects.current),
			"home is too far away to deliver")
	check_equal(home.storage.get_room(game.data.resource(&"wood")),
			home.storage.get_capacity(game.data.resource(&"wood")) - 50.0, "nor does its excess go")


func test_visitors_stay_where_they_came() -> void:
	_start()
	var visits := game.world.visits
	var visit := Visit.new()
	visit.definition = TravellerDef.new()
	visit.seconds_left = 100.0
	visit.joins_as_worker = true
	visit.region = World.HOME
	visits.here = [visit]
	home.buildings.build(game.data.building(&"hut"), Vector2i(1, 0))
	game.world.current = north
	visits.tick(game.world, 1.0)
	check(visits.get_visits_in(NORTH).is_empty(), "nobody in the north")
	check(not visits.accept(visit, game.world), "too far away to talk to")
	game.world.current = home
	check(visits.accept(visit, game.world), "still waiting at home")
	check_equal(home.workforce.count, 1, "and joins there")


func test_pieces_of_stars_stay_where_they_fell() -> void:
	_start()
	var sky := game.world.sky
	sky.current = SkyEventDef.new()
	sky.pieces = {Vector2i(1, 1): true}
	sky.pieces_region = World.HOME
	game.world.current = north
	check(sky.get_pieces_in(NORTH).is_empty(), "none in the north")
	check(not sky.collect(Vector2i(1, 1), game.world), "nothing to pick up there")
	game.world.current = home
	check(sky.collect(Vector2i(1, 1), game.world), "but at home")


func test_both_are_saved() -> void:
	var wonder := game.data.add_project()
	_start()
	game.world.projects.start(wonder, Vector2i(-2, 0), north)
	north.storage.add(&"wood", 7.0)
	game.world.current = north
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_equal(loaded.settlements.size(), 2, "both")
	check_equal(loaded.current.region, NORTH, "the one the player looked at")
	check_equal(loaded.current.storage.get_amount(&"wood"), 7.0, "its stock")
	check_equal(loaded.current.map.get_climate(TestWorld.CAMP), TerrainMap.Climate.FREEZING,
			"its climate")
	check(loaded.current.map.project_hexes.has(Vector2i(-2, 0)), "its project")
	check(loaded.get_settlement(World.HOME).map.project_hexes.is_empty(), "nowhere else")


## The land used to be saved with the world.
func test_older_saves_still_load() -> void:
	game.start().give({&"wood": 7})
	game.settlement.map.reveal_around(TestWorld.CAMP, 7)
	game.settlement.exploration.ruins_explored_count = 2
	var data := game.world.to_save_data()
	data.erase("current")
	var saved: Dictionary = data.settlements[0]
	saved.erase("region")
	saved.terrain.erase("climates")
	for part: String in ["terrain", "layout", "map", "exploration"]:
		data[part] = saved[part]
		saved.erase(part)
	var loaded := World.from_save_data(data, game.data.catalog)
	check_equal(loaded.current.region, World.HOME, "at home")
	check_equal(loaded.current.storage.get_amount(&"wood"), 7.0, "stock")
	check_equal(loaded.current.map.revealed.size(), game.settlement.map.revealed.size(), "view")
	check_equal(loaded.current.exploration.ruins_explored_count, 2, "ruins")
	check_equal(loaded.current.map.get_climate(TestWorld.CAMP), TerrainMap.Climate.TEMPERATE,
			"all five climates")


func _start() -> void:
	home = game.with_water([LAKE]).start().settlement
	var other := TestWorld.new().with_water([LAKE])
	other.terrain.climates = [TerrainMap.Climate.FREEZING]
	north = game.world.found_settlement(NORTH, other.terrain, other.layout)
