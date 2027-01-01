extends TestCase
## Treasures: one building each, stronger with every copy, and never lost.

const FARM := Vector2i(2, 0)
const MINE := Vector2i(4, 0)

var game := TestWorld.new().with_deposit(MINE, &"ore")
var delve := game.data.add_delve()
var for_farms := delve.treasures[0]
var for_mines := delve.treasures[1]
var treasures: Treasures


func test_only_one_building_gets_better() -> void:
	_start()
	var farm := game.put(&"farm", FARM)
	var other := game.put(&"farm", Vector2i(-2, 0))
	check(not treasures.put(for_farms, game.settlement, FARM, game.world), "not found yet")
	treasures.add(for_farms, game.world)
	check(not treasures.put(for_farms, game.settlement, MINE, game.world), "nothing is there")
	check(treasures.put(for_farms, game.settlement, FARM, game.world), "in the farm")
	check_near(game.settlement.work_speed.get_output_factor(farm), 1.4, "40% more")
	check_near(game.settlement.work_speed.get_output_factor(other), 1.0, "only there")


func test_it_has_to_fit() -> void:
	_start()
	game.put(&"farm", FARM)
	treasures.add(for_mines, game.world)
	check(not treasures.put(for_mines, game.settlement, FARM, game.world), "not into a farm")
	check(treasures.get_fitting(game.data.building(&"farm")).is_empty(), "nor offered")
	check_equal(treasures.get_fitting(game.data.building(&"mine")), [for_mines], "but for mines")


func test_copies_make_it_stronger() -> void:
	_start()
	var farm := game.put(&"farm", FARM)
	var levels: Array[int] = []
	for i in 7:
		treasures.add(for_farms, game.world)
		levels.append(treasures.get_level(for_farms))
	check_equal(levels, [1, 2, 2, 3, 3, 3, 4] as Array[int], "every level takes one more")
	check_equal(treasures.get_missing(for_farms), 4, "for the fifth")
	treasures.put(for_farms, game.settlement, FARM, game.world)
	check_near(game.settlement.work_speed.get_output_factor(farm), 1.0 + 0.4 * 1.75, "level 4")
	check_equal(for_farms.describe(4), "70% more", "says the same")


func test_it_moves_and_comes_back_from_ruins() -> void:
	_start()
	var farm := game.put(&"farm", FARM)
	var other := game.put(&"farm", Vector2i(-2, 0))
	treasures.add(for_farms, game.world)
	treasures.put(for_farms, game.settlement, FARM, game.world)
	treasures.put(for_farms, game.settlement, other.position, game.world)
	check_near(game.settlement.work_speed.get_output_factor(farm), 1.0, "gone from the first")
	check_near(game.settlement.work_speed.get_output_factor(other), 1.4, "in the second")
	game.settlement.buildings.remove(other.position)
	game.world.tick(0.05)
	check(treasures.has(for_farms) and treasures.get_spot(for_farms) == null, "safe at home")


func test_its_carrier_can_take_more() -> void:
	_start()
	game.put(&"farm", FARM)
	for_farms.modifiers = [TestData.modifier(ModifierDef.Stat.CARRIER_LOAD, 0.5)]
	treasures.add(for_farms, game.world)
	treasures.put(for_farms, game.settlement, FARM, game.world)
	var stores := game.settlement.stores
	check_equal(stores.get_carrier_load(FARM), 15.0, "half more")
	check_equal(stores.get_capacity(FARM), 60.0, "and its store holds as many loads")
	check_equal(stores.get_carrier_load(MINE), 10.0, "others take the same")


func test_income_without_workers_can_grow_in_one_building() -> void:
	_start()
	var knowledge := game.data.resource(&"knowledge")
	game.data.building(&"hut").income = game.data.amounts({&"knowledge": 3})
	game.put(&"hut", Vector2i(1, 0))
	game.put(&"hut", Vector2i(0, 1))
	for_farms.fits_into = [&"hut"]
	for_farms.modifiers = [TestData.modifier(ModifierDef.Stat.STEADY_INCOME, 1.0)]
	treasures.add(for_farms, game.world)
	check_near(game.settlement.steady_income.get_per_minute()[knowledge], 6.0, "two huts")
	treasures.put(for_farms, game.settlement, Vector2i(1, 0), game.world)
	check_near(game.settlement.steady_income.get_per_minute()[knowledge], 9.0, "one gives twice")


func test_it_is_saved_where_it_is() -> void:
	_start()
	game.put(&"farm", FARM)
	treasures.add(for_farms, game.world)
	treasures.put(for_farms, game.settlement, FARM, game.world)
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_near(loaded.current.work_speed.get_output_factor(
			loaded.current.buildings.get_at(FARM)), 1.4, "still works")


func test_markets_can_get_more_room() -> void:
	_start()
	game.data.building(&"hut").stalls = 1
	game.put(&"hut", Vector2i(1, 0))
	for_farms.fits_into = [&"hut"]
	for_farms.modifiers = [TestData.modifier(ModifierDef.Stat.STALLS, 2.0)]
	treasures.add(for_farms, game.world)
	treasures.put(for_farms, game.settlement, Vector2i(1, 0), game.world)
	check_equal(TravellerVisits.get_stall_count(game.world), 3, "two more")


func test_the_panels_show_them() -> void:
	_start()
	var farm := game.put(&"farm", FARM)
	var section := TreasureSection.new()
	section.refresh(game.world, farm)
	check(not section.visible, "nothing to show")
	treasures.add(for_farms, game.world)
	treasures.put(for_farms, game.settlement, FARM, game.world)
	section.refresh(game.world, farm)
	check(section.visible and section.choice.selected == 1, "the one in there")
	var box := DelveBox.new()
	box.refresh(game.world, null)
	check(not box.send_button.visible, "no delve was picked")
	box.free()
	section.free()


func _start() -> void:
	game.start()
	treasures = game.world.treasures
