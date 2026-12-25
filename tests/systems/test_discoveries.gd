extends TestCase

var game := TestWorld.new()
var discoveries: Discoveries


func test_discoveries_cost_something_and_come_in_order() -> void:
	_start()
	var metal := _get(&"metal")
	var steel := _get(&"steel")
	var storage := game.settlement.storage
	check(discoveries.is_made(_get(&"start")), "given")
	check(discoveries.is_revealed(metal), "next to the start")
	check(not discoveries.is_revealed(steel), "one further")
	check(not discoveries.make(metal, storage), "not enough knowledge")
	game.give({&"knowledge": 10})
	check(not discoveries.make(steel, storage), "metal comes first")
	check(discoveries.make(metal, storage), "made")
	check_equal(game.get_amount(&"knowledge"), 0.0, "paid")
	check(discoveries.is_revealed(steel), "shown now")
	check(not discoveries.make(metal, storage), "only once")


func test_discoveries_give_bonuses() -> void:
	_start()
	var smith := game.put(&"smith", Vector2i(1, 0))
	game.give({&"knowledge": 10})
	discoveries.make(_get(&"metal"), game.settlement.storage)
	check_near(game.settlement.work_speed.get_skill(smith), 1.5, "smiths are faster")


func test_some_need_something_on_the_map() -> void:
	var metal := _get(&"metal")
	metal.cost = {}
	metal.needs_place = DiscoveryDef.Place.HOME_IN_COLD
	_start()
	game.put(&"hut", Vector2i(1, 0))
	check(not discoveries.is_available(metal), "only a mild home")
	game.put(&"hut", Vector2i(0, -4))
	check(discoveries.is_available(metal), "a cold home")


func test_a_mine_on_the_right_landmark() -> void:
	var crater := LandmarkDef.new()
	crater.id = &"crater"
	game.with_deposit(Vector2i(4, 0), &"ore").with_deposit(Vector2i(-4, 0), &"ore")
	game.with_landmark(Vector2i(4, 0), crater)
	var metal := _get(&"metal")
	metal.needs_place = DiscoveryDef.Place.MINE_ON_LANDMARK
	metal.landmark_id = &"crater"
	_start()
	game.put(&"mine", Vector2i(-4, 0))
	check(not discoveries.has_place(metal), "a mine elsewhere")
	game.put(&"mine", Vector2i(4, 0))
	check(discoveries.has_place(metal), "a mine in the crater")


func test_fields_in_the_heat_or_by_a_mountain() -> void:
	game.terrain.soil.erase(Vector2i(-4, 0))
	game.terrain.mountains[Vector2i(-4, 0)] = true
	_start()
	var metal := _get(&"metal")
	for place: Array in [[DiscoveryDef.Place.FIELD_IN_HOT, Vector2i(0, 4)],
			[DiscoveryDef.Place.FIELD_BY_MOUNTAIN, Vector2i(-3, 0)]]:
		metal.needs_place = place[0]
		check(not discoveries.has_place(metal), "not yet")
		game.plant([place[1]])
		check(discoveries.has_place(metal), "with a field on %s" % place[1])


func _start() -> void:
	discoveries = game.start().world.discoveries


func _get(id: StringName) -> DiscoveryDef:
	return game.data.catalog.discoveries[id]
