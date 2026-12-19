extends SceneTree
## Headless rule tests. Run from the project folder:
##   godot --headless -s res://tests/run_tests.gd
## Exits with code 1 if a check fails or a script error occurs. Every method named test_* is run.

const TICK := 1.0 / 60.0
const SETTLEMENT := Vector2i(0, -5)
const FIELD := Vector2i(1, 0)
const RUINS := Vector2i(5, -5)
const CAVE := Vector2i(-5, 0)

var _failures := 0
var _error_counter := ErrorCounter.new()


func _initialize() -> void:
	OS.add_logger(_error_counter)
	var count := 0
	for method in get_method_list():
		var method_name: String = method.name
		if method_name.begins_with("test_"):
			count += 1
			var failures_before := _failures
			var errors_before := _error_counter.count
			call(method_name)
			if _error_counter.count > errors_before:
				_failures += 1
			print("%s  %s" % ["ok  " if _failures == failures_before else "FAIL", method_name])
	print("%d tests, %d failed checks" % [count, _failures])
	OS.remove_logger(_error_counter)
	quit(1 if _failures > 0 else 0)


func test_pixel_conversion_round_trips() -> void:
	for hex in HexMath.hexes_in_range(Vector2i.ZERO, 8):
		var center := HexMath.to_pixel(hex, 32.0)
		_check_equal(HexMath.from_pixel(center, 32.0), hex, "center")
		for corner in HexMath.corners(center, 32.0 * 0.95):
			_check_equal(HexMath.from_pixel(corner, 32.0), hex, "near corner")


func test_hex_range_and_distance() -> void:
	_check_equal(HexMath.hexes_in_range(Vector2i.ZERO, 5).size(), 91, "radius 5 size")
	for neighbor in HexMath.neighbors(Vector2i(2, -1)):
		_check_equal(HexMath.distance(Vector2i(2, -1), neighbor), 1, "neighbor distance")
	_check_equal(HexMath.distance(Vector2i(-2, 0), Vector2i(1, 1)), 4, "distance")


func test_starting_field_grows_only_by_clicks() -> void:
	var sim := _new_sim()
	_advance(sim, 60.0)
	_check_equal(sim.farmland[FIELD], 0.0, "no growth without a farmstead")
	for i in sim.balance.farmland_clicks:
		sim.work(FIELD)
	_check_equal(sim.food, sim.balance.normal_soil_food, "clicks still harvest")


func test_first_farmstead_must_reach_the_field() -> void:
	var sim := _new_sim()
	sim.food = sim.get_farmstead_cost() - 1
	_check_equal(sim.buy_farmstead_at(Vector2i.ZERO), false, "too poor")
	sim.food += 1
	_check_equal(sim.buy_farmstead_at(Vector2i(-2, 0)), false, "field out of reach")
	_check_equal(sim.buy_farmstead_at(FIELD), false, "on the field")
	_check_equal(sim.buy_farmstead_at(Vector2i(99, 0)), false, "off the map")
	_check_equal(sim.buy_farmstead_at(Vector2i.ZERO), true, "near the field")
	_check_equal(sim.food, 0, "food spent")
	_advance(sim, sim.balance.grow_seconds + 0.1)
	_check_equal(sim.is_ripe(FIELD), true, "field grows now")


func test_farmsteads_need_open_ground() -> void:
	var forest := Vector2i(2, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	sim.food = 10_000
	sim.wood = 10_000
	_check_equal(sim.buy_farmstead_at(forest), false, "on forest")
	_check_equal(sim.buy_farmstead_at(SETTLEMENT), false, "on the camp")
	_check_equal(sim.buy_farmstead_at(RUINS), false, "on ruins")
	_check_equal(sim.buy_farmstead_at(Vector2i.ZERO), false, "on a farmstead")
	_check_equal(sim.buy_farmstead_at(Vector2i(-4, 3)), true, "later ones go anywhere")


func test_each_farmstead_costs_more() -> void:
	var sim := _new_farm()
	var cost := sim.get_farmstead_cost()
	_check_equal(cost > sim.balance.first_farmstead_cost, true, "second costs more")
	_check_equal(sim.get_farmstead_wood_cost() > 0, true, "second one needs wood")
	sim.food = cost
	sim.wood = sim.get_farmstead_wood_cost()
	_check_equal(sim.buy_farmstead_at(Vector2i(-4, 3)), true, "second farmstead")
	_check_equal([sim.food, sim.wood], [0, 0], "both spent")
	_check_equal(sim.get_farmstead_cost() > cost, true, "third costs more")


func test_farmland_gets_pricier_as_the_settlement_spreads() -> void:
	var sim := _new_farm_with_fields(10)
	var crowded := sim.get_farmland_cost()
	sim.farmsteads[Vector2i(3, 0)] = FarmSim.GatheringPlace.new()
	_check_equal(sim.get_farmland_cost() < crowded * sim.balance.farmland_cost_per_farmstead, true,
			"less crowding still helps")
	# Equally crowded, but with twice the fields.
	for i in 9:
		sim.farmland[Vector2i(20 + i, 0)] = 0.0
	_check_equal(sim.get_farmland_cost() > crowded * 2, true, "never as cheap as before")


func test_later_buildings_need_materials() -> void:
	var sim := _new_farm()
	var workshop := _new_craft()
	var sawmill := _new_craft()
	_add_craft_building(sim, workshop)
	sim.balance.building_materials = [
		_new_material(ResearchDefinition.Place.FARMSTEADS, workshop, 2, 10),
		_new_material(ResearchDefinition.Place.FARMSTEADS, sawmill, 3, 5),
	]
	_check_equal(sim.get_materials(ResearchDefinition.Place.FARMSTEADS), _amounts({workshop: 10}),
			"second needs tools")
	_check_equal(sim.get_materials(ResearchDefinition.Place.HOMES), _amounts({}), "only farmsteads")
	var site := Vector2i(4, -2)
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim._products[workshop] = 9
	_check_equal(sim.buy_farmstead_at(site), false, "one tool short")
	sim._products[workshop] = 12
	_check_equal(sim.buy_farmstead_at(site), true, "enough")
	_check_equal(sim.get_product_count(workshop), 2, "tools spent")
	_check_equal(sim.get_materials(ResearchDefinition.Place.FARMSTEADS),
			_amounts({workshop: 30, sawmill: 5}), "third needs more, and more kinds")


func test_every_kind_of_building_can_need_materials() -> void:
	var sim := _new_sim(_new_flat_terrain([Vector2i(3, 0)]))
	sim.balance.homes = []
	var craft := _new_craft()
	var planks := _new_craft()
	var ore := _new_mineral_named("ore")
	var cave := Vector2i(4, 1)
	sim.explored_caves[cave] = ore
	_build_hut(sim)
	for place: ResearchDefinition.Place in ResearchDefinition.Place.values():
		sim.balance.building_materials.append(_new_material(place, planks, 1, 4))
	var village := sim.get_village_sites()
	var purchases: Dictionary[String, Callable] = {
		"farmstead": sim.buy_farmstead_at.bind(Vector2i(0, 0)),
		"lumber camp": sim.buy_lumber_camp_at.bind(Vector2i(2, 0)),
		"mine": sim.build_mine.bind(cave),
		"hut": sim.buy_hut_at.bind(village[0]),
		"craft building": sim.buy_craft_building_at.bind(village[1], craft),
	}
	sim.are_lumber_camps_unlocked = true
	sim.food = 1_000_000
	sim.wood = 1_000_000
	for kind in purchases:
		sim._products[planks] = 0
		_check_equal(purchases[kind].call(), false, "%s without planks" % kind)
		sim._products[planks] = 1000
		_check_equal(purchases[kind].call(), true, "%s with planks" % kind)
		_check_equal(sim.get_product_count(planks) < 1000, true, "%s uses them up" % kind)


func test_building_materials_can_be_made_in_time() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	_check_equal(balance.building_materials.is_empty(), false, "later buildings need something")
	for material in balance.building_materials:
		_check_equal(balance.craft_buildings.has(material.made_by), true, "somebody makes it")
		# Otherwise the first building that makes it would need it.
		_check_equal(material.first_at > 1, true, "the first building of a kind never needs it")


func test_prices_never_overflow() -> void:
	var sim := _new_farm()
	for i in 200:
		sim.farmsteads[Vector2i(i, 50)] = FarmSim.GatheringPlace.new()
	_check_equal(sim.get_farmstead_cost() > 1_000_000_000, true, "farmstead")
	_check_equal(sim.get_farmland_cost() > 1_000_000_000, true, "farmland")


func test_amounts_are_shortened() -> void:
	var expected: Dictionary[int, String] = {
		0: "0", 9999: "9999", 10_000: "10.0K", 12_399: "12.3K", 999_999: "999K",
		1_000_000: "1.00M", 2_456_789: "2.45M", 7_000_000_000: "7.00B",
	}
	for value in expected:
		_check_equal(CostText.amount(value), expected[value], "amount")


func test_fields_grow_only_in_farmstead_reach() -> void:
	var sim := _new_farm()
	for hex: Vector2i in [Vector2i(2, 0), Vector2i(3, 0)]:
		sim.food = sim.get_farmland_cost()
		_check_equal(sim.buy_farmland_at(hex), true, "placed")
	_advance(sim, sim.balance.grow_seconds + 0.1)
	_check_equal(sim.is_ripe(Vector2i(2, 0)), true, "2 hexes away")
	_check_equal(sim.farmland[Vector2i(3, 0)], 0.0, "3 hexes away")


func test_farmland_needs_a_farmstead_and_must_touch_the_farm() -> void:
	var sim := _new_sim()
	sim.food = 1000
	_check_equal(sim.buy_farmland_at(Vector2i(2, 0)), false, "before any farmstead")
	sim = _new_farm()
	sim.food = 1000
	_check_equal(sim.buy_farmland_at(Vector2i(3, 0)), false, "gap")
	_check_equal(sim.buy_farmland_at(Vector2i.ZERO), false, "on farmstead")
	_check_equal(sim.buy_farmland_at(FIELD), false, "on farmland")
	_check_equal(sim.buy_farmland_at(Vector2i(2, 0)), true, "next to farmland")


func test_farmland_costs_food_and_gets_pricier() -> void:
	var sim := _new_farm()
	var cost := sim.get_farmland_cost()
	sim.food = cost - 1
	_check_equal(sim.buy_farmland_at(Vector2i(2, 0)), false, "too poor")
	sim.food = cost
	_check_equal(sim.buy_farmland_at(Vector2i(2, 0)), true, "exact cost")
	_check_equal(sim.food, 0, "food spent")
	_check_equal(sim.get_farmland_cost() > cost, true, "next one costs more")


func test_farm_can_fill_the_map_then_stops() -> void:
	var sim := _new_farm_with_fields(88)
	_check_equal(sim.farmland.size(), 88, "all but farmstead, camp and ruins")
	sim.food = 1_000_000_000
	_check_equal(sim.can_buy_farmland(), false, "nothing left to buy")


func test_only_ripe_farmland_can_be_harvested() -> void:
	var sim := _new_farm()
	_advance(sim, sim.balance.grow_seconds * 0.9)
	_check_equal(sim.harvest(FIELD), false, "still growing")
	_advance(sim, sim.balance.grow_seconds * 0.2)
	_check_equal(sim.harvest(FIELD), true, "ripe")
	_check_equal(sim.food, sim.balance.normal_soil_food, "food gained")
	_check_equal(sim.harvest(FIELD), false, "has to regrow")


func test_soil_decides_the_yield() -> void:
	var terrain := _new_flat_terrain()
	terrain.soil[FIELD] = TerrainMap.Soil.POOR
	terrain.soil[Vector2i(0, 1)] = TerrainMap.Soil.RICH
	var sim := _new_farm(terrain)
	sim.food = sim.get_farmland_cost()
	sim.buy_farmland_at(Vector2i(0, 1))
	_advance(sim, sim.balance.grow_seconds + 0.1)
	sim.harvest(FIELD)
	_check_equal(sim.food, sim.balance.poor_soil_food, "poor")
	sim.food = 0
	sim.harvest(Vector2i(0, 1))
	_check_equal(sim.food, sim.balance.rich_soil_food, "rich")


func test_every_click_count_is_exact() -> void:
	# Shares like 1/3 or 1/49 don't add up to exactly 1.0 in floating point.
	for clicks in range(1, 200):
		var sim := _new_farm()
		sim.balance.farmland_clicks = clicks
		for i in clicks - 1:
			sim.work(FIELD)
		_check_equal(sim.food, 0, "%d clicks, one short" % clicks)
		sim.work(FIELD)
		_check_equal(sim.food, sim.balance.normal_soil_food, "%d clicks" % clicks)


func test_workers_need_a_farmstead_food_and_room() -> void:
	var sim := _new_sim()
	sim.food = 1_000_000
	_check_equal(sim.hire_worker(), false, "no farmstead")
	sim = _new_farm()
	sim.food = sim.get_worker_cost() - 1
	_check_equal(sim.hire_worker(), false, "too poor")
	sim.food = 1_000_000
	for i in sim.balance.settlement_housing:
		_check_equal(sim.hire_worker(), true, "room in the camp")
	_check_equal(sim.hire_worker(), false, "camp is full")
	_build_hut(sim)
	sim.food = 1_000_000
	for i in sim.balance.hut_housing:
		_check_equal(sim.hire_worker(), true, "room in the hut")
	_check_equal(sim.hire_worker(), false, "hut is full")


func test_huts_need_a_lumber_camp_and_touch_the_village() -> void:
	# The camp is at (0, -5), on the edge of the map.
	var tree := Vector2i(0, -4)
	var sim := _new_farm(_new_flat_terrain([tree]))
	sim.food = 1_000_000
	sim.wood = 1_000_000
	_check_equal(sim.buy_hut_at(tree), false, "before any lumber camp")
	_add_camp(sim, Vector2i(-1, -2))
	sim.food = sim.get_hut_cost()
	sim.wood = sim.get_hut_wood_cost()
	_check_equal(sim.buy_hut_at(Vector2i(0, -3)), false, "not touching the camp")
	_check_equal(sim.buy_hut_at(SETTLEMENT), false, "on the camp")
	_check_equal(sim.buy_hut_at(tree), true, "next to the camp, clearing trees")
	_check_equal([sim.food, sim.wood], [0, sim.balance.wood_from_clearing], "both spent")
	_check_equal(sim.forests.has(tree), false, "trees gone")
	_check_equal(sim.can_place_in_village(Vector2i(0, -3)), true, "next to a hut")
	_check_equal(sim.buy_farmland_at(tree), false, "farmland can't replace a hut")


func test_workers_are_assigned_and_removed() -> void:
	var sim := _new_farm()
	_check_equal(sim.assign_worker(Vector2i.ZERO), false, "nobody to assign")
	_hire(sim)
	_check_equal(sim.idle_worker_count, 1, "new workers are idle")
	_check_equal(sim.assign_worker(FIELD), false, "a field is not a workplace")
	_check_equal(sim.assign_worker(Vector2i.ZERO), true, "assigned")
	_check_equal(sim.assign_worker(Vector2i.ZERO), false, "nobody left")
	_check_equal(sim.unassign_worker(Vector2i.ZERO), true, "removed")
	_check_equal(sim.unassign_worker(Vector2i.ZERO), false, "nobody there")
	_check_equal([sim.idle_worker_count, sim.worker_count], [1, 1], "idle again")


func test_idle_workers_do_nothing() -> void:
	var sim := _new_farm()
	_hire(sim)
	_advance(sim, 30.0)
	_check_equal(sim.food, 0, "no harvest")


func test_worker_harvests_at_its_own_pace() -> void:
	# Plenty of ripe farmland, so only the worker's speed limits the result.
	var sim := _new_farm_with_fields(10)
	_advance(sim, sim.balance.grow_seconds + 0.1)
	_staff(sim, Vector2i.ZERO)
	_advance(sim, sim.balance.worker_harvest_seconds * 10.0 + 0.1)
	_check_equal(sim.food, 10 * sim.balance.normal_soil_food, "ten harvests")


func test_workers_take_turns_between_fields() -> void:
	var sim := _new_farm_with_fields(5)
	_staff(sim, Vector2i.ZERO)
	_advance(sim, sim.balance.grow_seconds + 0.1)
	var visited: Dictionary[Vector2i, bool] = {}
	sim.harvested.connect(func(hex: Vector2i, _by_worker: bool) -> void: visited[hex] = true)
	_advance(sim, sim.balance.worker_harvest_seconds * 5.0 + 0.1)
	_check_equal(visited.size(), 5, "every field")


func test_workers_only_harvest_around_their_farmstead() -> void:
	var sim := _new_farm()
	var far := Vector2i(-4, 3)
	sim.food = sim.get_farmstead_cost()
	sim.wood = sim.get_farmstead_wood_cost()
	sim.buy_farmstead_at(far)
	_staff(sim, far)
	_advance(sim, 30.0)
	_check_equal(sim.food, 0, "the field belongs to the other farmstead")


func test_useful_worker_count_is_enough_and_not_too_many() -> void:
	var sim := _new_farm_with_fields(9)
	var useful := sim.get_useful_worker_count(Vector2i.ZERO)
	sim.huts[Vector2i(0, -4)] = 0
	sim.huts[Vector2i(1, -5)] = 0
	for i in useful - 1:
		_staff(sim, Vector2i.ZERO)
	var understaffed := _measure_food(sim)
	_staff(sim, Vector2i.ZERO)
	var staffed := _measure_food(sim)
	_staff(sim, Vector2i.ZERO)
	_check_equal(staffed > understaffed, true, "the last useful worker adds food")
	_check_equal(_measure_food(sim) <= staffed * 1.02, true, "one more adds nothing")


func test_ruins_need_a_worker_and_unlock_lumber_camps() -> void:
	var sim := _new_farm(_new_flat_terrain([Vector2i(-3, 0)]))
	sim.food = 1000
	_check_equal(sim.buy_lumber_camp_at(Vector2i(-2, 0)), false, "camp still locked")
	_check_equal(sim.explore_ruins(RUINS), false, "no worker yet")
	_hire(sim)
	sim.food = 0
	_check_equal(sim.explore_ruins(FIELD), false, "not ruins")
	_check_equal(sim.explore_ruins(RUINS), true, "explored")
	_check_equal([sim.food, sim.wood],
			[sim.balance.ruins_food, sim.balance.ruins_wood], "reward")
	_check_equal(sim.explore_ruins(RUINS), false, "only once")
	sim.food = sim.get_lumber_camp_cost()
	sim.wood = 0
	_check_equal(sim.buy_lumber_camp_at(Vector2i(-2, 0)), true, "first camp needs no wood")


func test_lumber_camp_placement() -> void:
	var forest := Vector2i(-3, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	sim.are_lumber_camps_unlocked = true
	sim.food = 1000
	_check_equal(sim.buy_lumber_camp_at(forest), false, "on forest")
	_check_equal(sim.buy_lumber_camp_at(Vector2i.ZERO), false, "on farmstead")
	_check_equal(sim.buy_lumber_camp_at(FIELD), false, "on farmland")
	_check_equal(sim.buy_lumber_camp_at(Vector2i(3, 0)), false, "no forest in reach")
	_check_equal(sim.buy_lumber_camp_at(Vector2i(-2, 0)), true, "valid site")
	_check_equal(sim.buy_farmland_at(Vector2i(-2, 0)), false, "farmland can't replace a camp")


func test_forest_needs_a_lumber_camp_to_be_worked() -> void:
	var near := Vector2i(2, 0)
	var far := Vector2i(-4, 0)
	var sim := _new_farm(_new_flat_terrain([near, far]))
	_check_equal(sim.work(near), false, "touching farmland is not enough")
	_add_camp(sim, Vector2i(2, 1))
	sim.wood = 0
	_check_equal(sim.work(near), true, "in camp reach")
	_check_equal(sim.wood, sim.balance.wood_per_chop, "one click chops a grown forest")
	_check_equal(sim.work(far), false, "out of camp reach")
	for i in sim.balance.forest_clicks:
		sim.work(near)
	_check_equal(sim.wood, 2 * sim.balance.wood_per_chop, "clicks regrow it")


func test_chopped_forest_grows_back() -> void:
	var forest := Vector2i(2, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	sim.forests[forest] = 0.0
	_advance(sim, sim.balance.forest_regrow_seconds * 0.9)
	_check_equal(sim.forests[forest] < 1.0, true, "still growing")
	_advance(sim, sim.balance.forest_regrow_seconds * 0.2)
	_check_equal(sim.forests[forest], 1.0, "grown back")


func test_clearing_forest_gives_wood_by_growth_and_removes_it() -> void:
	for growth: float in [1.0, 0.0]:
		var forest := Vector2i(2, 0)
		var sim := _new_farm(_new_flat_terrain([forest]))
		sim.forests[forest] = growth
		sim.food = sim.get_farmland_cost()
		_check_equal(sim.buy_farmland_at(forest), true, "forest can become farmland")
		_check_equal(sim.wood, int(sim.balance.wood_from_clearing * growth), "clearing wood")
		_check_equal(sim.forests.has(forest), false, "forest gone")


func test_camp_chops_only_forests_in_reach() -> void:
	# The first two forests are 1 and 2 hexes from the camp, the last one 3.
	var sim := _new_farm(_new_flat_terrain([Vector2i(-3, 0), Vector2i(-4, 0), Vector2i(-5, 0)]))
	_add_camp(sim, Vector2i(-2, 0))
	_staff(sim, Vector2i(-2, 0))
	_advance(sim, sim.balance.worker_chop_seconds * 3.0 + 0.1)
	_check_equal(sim.wood, 2 * sim.balance.wood_per_chop, "two chops")
	_check_equal(sim.forests[Vector2i(-5, 0)], 1.0, "far forest untouched")


func test_lumber_worker_speed_is_the_limit_with_many_forests() -> void:
	var forests := HexMath.hexes_in_range(Vector2i(-3, 0), 2)
	forests.erase(Vector2i(-3, 0))
	forests.erase(Vector2i(-1, 0))
	var sim := _new_farm(_new_flat_terrain(forests))
	_add_camp(sim, Vector2i(-3, 0))
	_advance(sim, 30.0)
	_check_equal(sim.wood, 0, "nothing happens without workers")
	_staff(sim, Vector2i(-3, 0))
	_advance(sim, sim.balance.worker_chop_seconds * 20.0 + 0.1)
	_check_equal(sim.wood, 20 * sim.balance.wood_per_chop, "twenty chops")


func test_camps_sharing_forests_do_not_double_the_wood() -> void:
	var forests: Array[Vector2i] = [Vector2i(-3, 0), Vector2i(-3, 1)]
	var alone := _new_farm(_new_flat_terrain(forests))
	_add_camp(alone, Vector2i(-2, 0))
	_staff(alone, Vector2i(-2, 0))
	var shared := _new_farm(_new_flat_terrain(forests))
	_add_camp(shared, Vector2i(-2, 0))
	_add_camp(shared, Vector2i(-4, 1))
	_staff(shared, Vector2i(-2, 0))
	_staff(shared, Vector2i(-4, 1))
	shared.wood = 0
	_advance(alone, 125.0)
	_advance(shared, 125.0)
	_check_equal(shared.wood <= alone.wood + forests.size(), true, "regrowth is the limit")


func test_camp_survives_losing_its_forests() -> void:
	var forest := Vector2i(2, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	_add_camp(sim, Vector2i(3, 0))
	_staff(sim, Vector2i(3, 0))
	sim.food = sim.get_farmland_cost()
	sim.buy_farmland_at(forest)
	sim.wood = 0
	_advance(sim, 30.0)
	_check_equal(sim.wood, 0, "nothing left to chop")


func test_craft_building_unlock_cost_and_placement() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	sim.food = 1_000_000
	sim.wood = 1_000_000
	_check_equal(sim.buy_craft_building_at(Vector2i(0, -4), craft), false, "before any hut")
	_build_hut(sim)
	sim.food = sim.get_craft_building_cost(craft)
	sim.wood = sim.get_craft_building_wood_cost(craft)
	_check_equal(sim.buy_craft_building_at(Vector2i(-4, 3), craft), false, "outside the village")
	var site := sim.get_village_sites()[0]
	_check_equal(sim.buy_craft_building_at(site, craft), true, "in the village")
	_check_equal([sim.food, sim.wood], [0, 0], "both spent")
	_check_equal(sim.get_craft_building_cost(craft) > craft.base_food_cost, true, "next is pricier")
	_check_equal(sim.get_craft_building_cost(_new_craft()), craft.base_food_cost,
			"other kinds have their own price")


func test_craft_workers_use_resources_and_wait_without_them() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	var hex := _add_craft_building(sim, craft)
	_staff(sim, hex)
	sim.food = craft.food_per_product * 3
	sim.wood = 0
	_advance(sim, craft.seconds_per_product * 5.0 + 0.1)
	_check_equal(sim.get_product_count(craft), 3, "three products")
	_check_equal(sim.food, 0, "food used up, never negative")


func test_upgrades_cost_products_and_stop_at_the_last_level() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	var research := _new_research(sim, ResearchDefinition.Effect.HUT_HOUSING, 1.0, craft)
	research.max_level = 2
	sim._products[craft] = 1000
	_check_equal(sim.buy_research(research), false, "building not standing yet")
	_add_craft_building(sim, craft)
	var cost := sim.get_research_cost(research)
	sim._products[craft] = cost - 1
	_check_equal(sim.buy_research(research), false, "too few products")
	sim._products[craft] = cost
	_check_equal(sim.buy_research(research), true, "exact cost")
	_check_equal(sim.get_product_count(craft), 0, "products spent")
	_check_equal(sim.get_research_cost(research) > cost, true, "next level costs more")
	sim._products[craft] = 1000
	_check_equal(sim.buy_research(research), true, "last level")
	_check_equal(sim.buy_research(research), false, "nothing left")


func test_upgrades_only_take_their_own_product() -> void:
	var sim := _new_farm()
	var payer := _new_craft()
	var other := _new_craft()
	var research := _new_research(sim, ResearchDefinition.Effect.HUT_HOUSING, 1.0, payer)
	_add_craft_building(sim, payer)
	_add_craft_building(sim, other)
	sim._products[other] = 1000
	_check_equal(sim.buy_research(research), false, "other products don't count")


func test_upgrades_are_listed_at_the_buildings_they_improve() -> void:
	var sim := _new_farm()
	var sawmill := _new_craft()
	var smelter := _new_craft()
	var places := ResearchDefinition.Place
	var by_place: Dictionary[ResearchDefinition.Place, ResearchDefinition] = {}
	for place: ResearchDefinition.Place in places.values():
		by_place[place] = _new_research(sim, ResearchDefinition.Effect.CRAFT_SPEED, 1.0, sawmill)
		by_place[place].place = place
	var saws := _new_research(sim, ResearchDefinition.Effect.OWN_CRAFT_SPEED, 1.0, sawmill)
	saws.place = places.CRAFT_BUILDINGS
	saws.craft_building = sawmill
	_check_equal(sim.get_research_at(Vector2i.ZERO).is_empty(), true, "nobody makes planks yet")

	var sawmill_hex := _add_craft_building(sim, sawmill)
	var smelter_hex := _add_craft_building(sim, smelter)
	var mine_hex := Vector2i(4, 1)
	sim.mines[mine_hex] = FarmSim.Mine.new(_new_mineral_named("ore"))
	var expected: Dictionary[Vector2i, Array] = {
		Vector2i.ZERO: [by_place[places.FARMSTEADS], by_place[places.CARRIERS]],
		sim.lumber_camps.keys()[0]: [by_place[places.LUMBER_CAMPS], by_place[places.CARRIERS]],
		mine_hex: [by_place[places.MINES], by_place[places.CARRIERS]],
		sim.huts.keys()[0]: [by_place[places.HOMES]],
		sawmill_hex: [by_place[places.CRAFT_BUILDINGS], saws],
		smelter_hex: [by_place[places.CRAFT_BUILDINGS]],
		SETTLEMENT: [],
	}
	for hex in expected:
		_check_equal(Array(sim.get_research_at(hex), TYPE_NIL, "", null), expected[hex],
				"research at %s" % hex)


func test_shown_output_matches_what_is_made() -> void:
	var sim := _new_farm_with_fields(6)
	_staff(sim, Vector2i.ZERO)
	var expected := sim.get_output_per_minute(Vector2i.ZERO)
	_advance(sim, 30.0)
	sim.food = 0
	_advance(sim, 300.0)
	_check_close(sim.food, roundi(expected * 5.0), "food, too few workers")
	for i in 8:
		sim.farmsteads[Vector2i.ZERO].cooldowns.append(0.0)
		sim.farmsteads[Vector2i.ZERO].worker_count += 1
	expected = sim.get_output_per_minute(Vector2i.ZERO)
	_advance(sim, 30.0)
	sim.food = 0
	_advance(sim, 300.0)
	_check_close(sim.food, roundi(expected * 5.0), "food, too few fields")

	sim = _new_sim(_new_flat_terrain([Vector2i(3, 0), Vector2i(3, 1)]))
	_add_camp(sim, Vector2i(2, 0))
	sim.lumber_camps[Vector2i(2, 0)].cooldowns = [0.0]
	sim.lumber_camps[Vector2i(2, 0)].worker_count = 1
	expected = sim.get_output_per_minute(Vector2i(2, 0))
	_advance(sim, 60.0)
	sim.wood = 0
	_advance(sim, 600.0)
	_check_close(sim.wood, roundi(expected * 10.0), "wood")


func test_every_upgrade_effect_changes_the_rules() -> void:
	var effects := ResearchDefinition.Effect
	var sim := _new_farm()
	var balance := sim.balance
	_research_once(sim, effects.GROWTH_SPEED, 1.0)
	_check_equal(sim.get_grow_seconds(), balance.grow_seconds / 2.0, "growth speed")
	_research_once(sim, effects.SOIL_YIELD, 1.0)
	_check_equal(sim.get_food_per_harvest(FIELD), balance.normal_soil_food * 2, "yield")
	_research_once(sim, effects.FARMSTEAD_REACH, 1.0)
	_check_equal(sim.get_farmstead_reach(), balance.farmstead_reach + 1, "reach")
	_check_equal(sim.has_farmstead_in_reach(Vector2i(3, 0)), true, "reach is used")
	_research_once(sim, effects.HARVEST_SPEED, 1.0)
	_check_equal(sim.get_harvest_seconds(), balance.worker_harvest_seconds / 2.0, "harvest speed")
	_research_once(sim, effects.WOOD_PER_CHOP, 1.0)
	_check_equal(sim.get_wood_per_chop(), balance.wood_per_chop + 1, "wood")
	var housing := sim.get_housing()
	_research_once(sim, effects.HUT_HOUSING, 1.0)
	_check_equal(sim.get_housing(), housing + sim.huts.size(), "room in every hut")
	var mineral := MineralDefinition.new()
	_research_once(sim, effects.MINING_SPEED, 1.0)
	_check_equal(sim.get_mining_seconds(mineral), mineral.seconds_per_piece / 2.0, "mining")
	_research_once(sim, effects.CHOP_SPEED, 1.0)
	_check_equal(sim.get_chop_seconds(), balance.worker_chop_seconds / 2.0, "chopping")
	var craft := _new_craft()
	_research_once(sim, effects.CRAFT_SPEED, 1.0)
	_check_equal(sim.get_craft_seconds(craft), craft.seconds_per_product / 2.0, "crafting")
	var worker_cost := sim.get_worker_cost()
	_research_once(sim, effects.WORKER_PRICE, 1.0)
	_check_equal(sim.get_worker_cost(), worker_cost / 2, "worker price")
	var hex := _add_craft_building(sim, craft)
	_research_once(sim, effects.CRAFT_CLICKS, 1.0)
	sim.food = 1000
	sim.work(hex)
	_check_equal(is_equal_approx(sim.craft_buildings[hex].progress,
			2.0 / craft.clicks_per_product), true, "craft clicks")


func test_growth_upgrade_leaves_clicks_alone() -> void:
	var sim := _new_farm()
	_research_once(sim, ResearchDefinition.Effect.GROWTH_SPEED, 9.0)
	sim.farmland[FIELD] = 0.0
	sim.work(FIELD)
	_check_equal(sim.farmland[FIELD], 1.0 / sim.balance.farmland_clicks, "same share per click")


## Guards the real data files against typos and half-filled entries.
func test_craft_building_files_are_complete() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	_check_equal(balance.craft_buildings.is_empty(), false, "has craft buildings")
	var used_effects: Dictionary[ResearchDefinition.Effect, bool] = {}
	var last_housing := balance.hut_housing
	for home in balance.homes:
		_check_equal(home.display_name.is_empty() or home.map_letter.is_empty(), false, "home names")
		_check_equal(home.housing > last_housing, true, "%s is bigger" % home.display_name)
		_check_equal(home.needs.get_per_minute().size() > 2, true, "needs more than a hut")
		last_housing = home.housing
		for product in home.product_costs:
			_check_equal(balance.craft_buildings.has(product), true, "its materials can be made")
	var used_ids: Dictionary[StringName, bool] = {}
	var definitions: Array[Resource] = []
	definitions.append_array(balance.minerals)
	definitions.append_array(balance.craft_buildings)
	definitions.append_array(balance.research)
	for definition in definitions:
		_check_equal(definition.id.is_empty() or used_ids.has(definition.id), false,
				"own id in %s" % definition.resource_path)
		used_ids[definition.id] = true
	for craft in balance.craft_buildings:
		_check_equal(craft.display_name.is_empty() or craft.product_name.is_empty()
				or craft.map_letter.is_empty(), false, "names in %s" % craft.resource_path)
		_check_equal(craft.food_per_product + craft.wood_per_product
				+ craft.minerals_per_product.size() > 0, true, "uses something")
		for mineral in craft.minerals_per_product:
			_check_equal(balance.minerals.has(mineral), true, "its minerals can be found")
	for research in balance.research:
		_check_equal(research.display_name.is_empty() or research.description.is_empty(), false,
				"texts in %s" % research.resource_path)
		_check_equal(balance.craft_buildings.has(research.paid_with), true, "can be paid for")
		_check_equal(research.effect == ResearchDefinition.Effect.OWN_CRAFT_SPEED
				and research.craft_building == null, false, "knows its building")
		_check_equal(used_effects.has(research.effect), false, "one research per effect")
		used_effects[research.effect] = true


func test_homes_improve_step_by_step() -> void:
	var smelter := _new_craft()
	var goldsmith := _new_craft()
	var house := _new_home(7, {smelter: 10})
	var manor := _new_home(15, {smelter: 40, goldsmith: 10})
	var sim := _new_farm()
	sim.balance.homes = [house, manor]
	_build_hut(sim)
	var hex: Vector2i = sim.huts.keys()[0]
	var rest := sim.balance.settlement_housing
	_check_equal(sim.are_tiers_unlocked(), false, "nobody makes iron bars yet")
	_add_craft_building(sim, smelter)
	_check_equal(sim.are_tiers_unlocked(), true, "known with the first smelter")

	sim.food = house.food_cost
	sim.wood = house.wood_cost
	sim._products = {smelter: 9, goldsmith: 0}
	_check_equal(sim.improve(hex), false, "one bar short")
	sim._products[smelter] = 10
	_check_equal(sim.improve(SETTLEMENT), false, "not a home")
	_check_equal(sim.improve(hex), true, "house built")
	_check_equal([sim.food, sim.wood, sim._products[smelter]], [0, 0, 0], "everything spent")
	_check_equal(sim.get_housing(), rest + 7, "room in a house")

	_check_equal(sim.get_next_tier(hex), null, "nobody makes jewelry yet")
	_add_craft_building(sim, goldsmith)
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim._products = {smelter: 1000, goldsmith: 9}
	_check_equal(sim.improve(hex), false, "jewelry missing")
	sim._products[goldsmith] = 10
	_check_equal(sim.improve(hex), true, "manor built")
	_check_equal(sim.get_housing(), rest + 15, "room in a manor")
	_check_equal(sim.improve(hex), false, "nothing better")


func test_better_workplace_files_are_complete() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var lists: Array[Array] = [balance.farmstead_tiers, balance.lumber_camp_tiers, balance.mine_tiers]
	for tier in balance.craft_building_tiers:
		_check_equal(balance.craft_buildings.has(tier.craft_building), true, "a listed building")
	lists.append(balance.craft_building_tiers)
	for tiers in lists:
		_check_equal(tiers.is_empty(), false, "has a better version")
		for tier: WorkplaceTier in tiers:
			_check_equal(tier.display_name.is_empty() or tier.description.is_empty(), false, "texts")
			_check_equal(tier.amount > 0.0, true, "%s does something" % tier.display_name)
			for product in tier.product_costs:
				_check_equal(balance.craft_buildings.has(product), true,
						"%s can be paid for" % tier.display_name)


func test_estate_workers_harvest_several_fields_per_trip() -> void:
	var sim := _new_farm_with_fields(6)
	var hex: Vector2i = sim.farmsteads.keys()[0]
	sim.balance.farmstead_tiers = [_new_tier(WorkplaceTier.Ability.FIELDS_PER_TRIP, 3.0)]
	_staff(sim, hex)
	var plain_workers := sim.get_useful_worker_count(hex)
	_improve(sim, hex)
	_check_equal(sim.get_useful_worker_count(hex) < plain_workers, true, "fewer workers needed")
	for field in sim.farmland:
		sim.farmland[field] = 1.0
	sim.farmsteads[hex].cooldowns[0] = 0.0
	sim.tick(TICK)
	_check_equal(sim.farmland.values().count(1.0), sim.farmland.size() - 3, "three harvested")
	# Nearly nothing ripe: one field is still worth the trip.
	for field in sim.farmland:
		sim.farmland[field] = 0.0
	sim.farmland[sim.farmland.keys()[0]] = 1.0
	sim.farmsteads[hex].cooldowns[0] = 0.0
	sim.tick(TICK)
	_check_equal(sim.farmsteads[hex].cooldowns[0] > 0.0, true, "harvested the only one")


func test_trees_near_a_foresters_lodge_regrow_faster() -> void:
	var sim := _new_sim(_new_flat_terrain([Vector2i(3, 0)]))
	_add_camp(sim, Vector2i(2, 0))
	var hex: Vector2i = sim.lumber_camps.keys()[0]
	sim.balance.lumber_camp_tiers = [_new_tier(WorkplaceTier.Ability.FOREST_REGROWTH, 2.0)]
	var near: Vector2i = sim.get_forests_in_camp_reach(hex)[0]
	var far := Vector2i(50, 50)
	sim.forests[far] = 0.0
	_improve(sim, hex)
	sim.forests[near] = 0.0
	_advance(sim, 3.0)
	_check_equal(is_equal_approx(sim.forests[near], sim.forests[far] * 2.0), true, "twice as fast")
	_check_equal(sim.forests[far] > 0.0, true, "others still grow")


func test_deep_mine_also_digs_up_another_mineral() -> void:
	var sim := _new_sim()
	var mined := _new_mineral_named("mined")
	var other := _new_mineral_named("other")
	sim.balance.minerals = [mined, other]
	sim.balance.mine_tiers = [_new_tier(WorkplaceTier.Ability.SECOND_MINERAL, 0.25)]
	var hex := Vector2i(4, 1)
	sim.explored_caves[hex] = mined
	sim.mines[hex] = FarmSim.Mine.new(mined)
	sim.mines[hex].worker_count = 1
	_check_equal(sim.is_mineral_discovered(other), false, "unknown before")
	_improve(sim, hex)
	_check_equal(sim.is_mineral_discovered(other), true, "found by digging deeper")
	_advance(sim, sim.get_mining_seconds(mined) * 8.0 + TICK)
	_check_equal(sim.get_mineral_count(mined), 8, "as much as before")
	_check_equal(sim.get_mineral_count(other), 2, "one more for every fourth piece")


func test_better_craft_building_makes_more_from_the_same() -> void:
	var sim := _new_sim()
	var sawmill := _new_craft()
	sawmill.wood_per_product = 3
	var smelter := _new_craft()
	var hex := _add_craft_building(sim, sawmill)
	var tier := _new_tier(WorkplaceTier.Ability.PRODUCTS_PER_BATCH, 2.0)
	tier.craft_building = sawmill
	sim.balance.craft_building_tiers = [tier]
	var smelter_hex := _add_craft_building(sim, smelter)
	_check_equal(sim.get_next_tier(smelter_hex), null, "only for its own kind")
	_improve(sim, hex)
	sim.food = 100
	sim.wood = 3
	for i in ceili(sawmill.clicks_per_product):
		sim.work(hex)
	_check_equal(sim.get_product_count(sawmill), 2, "two products")
	_check_equal(sim.wood, 0, "for the wood of one")


func test_only_known_and_affordable_buildings_can_be_improved() -> void:
	var sim := _new_farm()
	var hex: Vector2i = sim.farmsteads.keys()[0]
	var sawmill := _new_craft()
	var tier := _new_tier(WorkplaceTier.Ability.FIELDS_PER_TRIP, 3.0)
	tier.product_costs = {sawmill: 5}
	sim.balance.farmstead_tiers = [tier]
	sim.food = 10_000
	sim.wood = 10_000
	_check_equal(sim.are_tiers_unlocked(), false, "nobody makes planks yet")
	_check_equal(sim.get_next_tier(hex), null, "so it is not shown")
	_add_craft_building(sim, sawmill)
	sim.food = 10_000
	sim.wood = 10_000
	sim._products[sawmill] = 4
	_check_equal(sim.get_next_tier(hex), tier, "known now")
	_check_equal(sim.improve(hex), false, "one plank short")
	sim._products[sawmill] = 5
	_check_equal(sim.get_improvable_hexes(), [hex] as Array[Vector2i], "marked on the map")
	_check_equal(sim.improve(hex), true, "improved")
	_check_equal(sim.get_product_count(sawmill), 0, "planks used")
	_check_equal(sim.get_current_tier(hex), tier, "now an estate")
	_check_equal(sim.get_tier_food_cost(tier) > tier.food_cost, true, "the next one is pricier")


func test_craft_buildings_take_turns_at_scarce_wood() -> void:
	var sim := _new_farm()
	var workshop := _new_craft()
	var sawmill := _new_craft()
	var smelter := _new_craft()
	for craft: CraftBuildingDefinition in [workshop, sawmill, smelter]:
		craft.food_per_product = 0
	workshop.wood_per_product = 2
	sawmill.wood_per_product = 3
	# Waits for ore that never comes, which must not hold up the others.
	smelter.wood_per_product = 4
	smelter.minerals_per_product = {_new_mineral_named("ore"): 1}
	for craft: CraftBuildingDefinition in [smelter, workshop, sawmill]:
		var building := FarmSim.CraftBuilding.new(craft)
		building.worker_count = 8
		sim.craft_buildings[Vector2i(sim.craft_buildings.size(), 5)] = building
	sim.wood = 0
	for i in 50:
		sim.wood += 1
		_advance(sim, 3.0)
	_check_equal(sim.get_product_count(workshop) >= 9, true, "workshop gets its share")
	_check_equal(sim.get_product_count(sawmill) >= 9, true, "sawmill gets its share")


func test_finer_saws_only_speed_up_their_own_building() -> void:
	var sim := _new_sim()
	var sawmill := _new_craft()
	var smelter := _new_craft()
	var saws := _new_research(sim, ResearchDefinition.Effect.OWN_CRAFT_SPEED, 1.0, sawmill)
	saws.craft_building = sawmill
	_add_craft_building(sim, sawmill)
	var plain_seconds := sim.get_craft_seconds(smelter)
	_buy_once(sim, saws)
	_check_equal(sim.get_craft_seconds(sawmill), sawmill.seconds_per_product / 2.0, "sawmill")
	_check_equal(sim.get_craft_seconds(smelter), plain_seconds, "not the smelter")


func test_timber_frames_lower_every_wood_price() -> void:
	var sim := _new_farm()
	var sawmill := _new_craft()
	sawmill.base_wood_cost = 40
	var frames := _new_research(sim, ResearchDefinition.Effect.BUILDING_WOOD, 1.0, sawmill)
	_add_craft_building(sim, sawmill)
	var home := _new_home(7, {})
	var prices := func() -> Array[int]:
		return [sim.get_farmstead_wood_cost(), sim.get_lumber_camp_wood_cost(),
				sim.get_hut_wood_cost(), sim.get_mine_wood_cost(),
				sim.get_craft_building_wood_cost(sawmill), sim.get_tier_wood_cost(home)]
	var full: Array[int] = prices.call()
	_buy_once(sim, frames)
	var lower: Array[int] = prices.call()
	for i in full.size():
		_check_equal(absi(lower[i] * 2 - full[i]) <= 1 and full[i] > 1, true,
				"price %d: %d became %d" % [i, full[i], lower[i]])


func test_saves_from_before_better_workplaces_still_load() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), 4)
	var layout := StartingLayout.generate(terrain, 4, balance.minerals)
	var data := _new_busy_settlement(terrain, layout, balance).to_save_data()
	for kind: String in ["farmsteads", "lumber_camps", "mines", "craft_buildings"]:
		for hex: Vector2i in data[kind]:
			for key: String in ["level", "second_mineral", "second_progress"]:
				data[kind][hex].erase(key)
	var sim := FarmSim.from_save_data(data, terrain, layout, balance)
	for hexes: Array in [sim.farmsteads.keys(), sim.lumber_camps.keys(), sim.mines.keys(),
			sim.craft_buildings.keys()]:
		_check_equal(hexes.is_empty(), false, "still there")
		for hex: Vector2i in hexes:
			_check_equal(sim.get_building_level(hex), 0, "plain")
	_advance(sim, 5.0)


func test_homes_use_up_what_they_need() -> void:
	var sim := _new_farm()
	_build_hut(sim)
	sim.balance.hut_needs = _new_needs(60.0, 6.0)
	sim.food = 1000
	sim.wood = 1000
	_advance(sim, 60.0)
	_check_equal([1000 - sim.food, 1000 - sim.wood], [60, 6], "used in a minute")
	_check_equal(sim.get_work_speed(), 1.0, "full speed")
	_check_equal(sim.get_missing_home_needs(), [], "nothing missing")


func test_shortage_slows_workers_but_never_stops_them() -> void:
	var sim := _new_farm()
	_build_hut(sim)
	sim.balance.settlement_housing = 0
	sim.balance.hut_needs = _new_needs(60.0, 60.0)
	sim.food = 0
	sim.wood = 100_000
	_advance(sim, 200.0)
	_check_equal(is_equal_approx(snappedf(sim.get_work_speed(), 0.01), 0.75), true, "half the needs")
	_check_equal(sim.get_missing_home_needs(), [&"food"], "food is missing")
	sim.wood = 0
	_advance(sim, 200.0)
	_check_equal(is_equal_approx(snappedf(sim.get_work_speed(), 0.01), 0.5), true, "nothing at all")
	_check_equal([sim.food, sim.wood], [0, 0], "never negative")
	sim.food = 1000
	sim.wood = 1000
	_advance(sim, 120.0)
	_check_equal(sim.get_work_speed() > 0.99, true, "recovers")
	_check_equal(sim.food, 1000 - 120, "no debt to pay back")


func test_slow_workers_make_less() -> void:
	var sim := _new_sim()
	sim.mines[Vector2i(4, 1)] = FarmSim.Mine.new(_new_mineral_named("ore"))
	sim.mines[Vector2i(4, 1)].worker_count = 1
	_build_hut(sim)
	sim.balance.settlement_housing = 0
	var full := sim.get_output_per_minute(Vector2i(4, 1))
	sim.balance.hut_needs = _new_needs(60.0, 0.0)
	sim.food = 0
	_advance(sim, 200.0)
	_check_equal(snappedf(sim.get_output_per_minute(Vector2i(4, 1)) / full, 0.01), 0.5, "shown")
	var mineral := sim.mines[Vector2i(4, 1)].mineral
	var before := sim.get_mineral_count(mineral)
	_advance(sim, 600.0)
	_check_close(sim.get_mineral_count(mineral) - before, roundi(full * 5.0), "dug up")


func test_more_room_in_homes_means_more_needs() -> void:
	var sim := _new_farm()
	_build_hut(sim)
	sim.balance.hut_needs = _new_needs(30.0, 0.0)
	_research_once(sim, ResearchDefinition.Effect.HUT_HOUSING, float(sim.balance.hut_housing))
	_check_equal(sim.get_home_needs(0), {&"food": 60.0}, "twice the room")


func test_crafts_leave_what_homes_need() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	craft.food_per_product = 50
	var hex := _add_craft_building(sim, craft)
	sim.balance.hut_needs = _new_needs(80.0, 0.0)
	sim.craft_buildings[hex].worker_count = 50
	# The developer's example: 100 food, homes need 80, a craft would use 50.
	sim.food = 100
	_check_equal(sim.can_craft(hex), false, "not for clicks either")
	_advance(sim, 55.0)
	_check_equal(sim.get_product_count(craft), 0, "nothing crafted")
	_check_equal(sim.get_missing_home_needs(), [], "homes got theirs")
	sim.food = 80 + 50
	_check_equal(sim.can_craft(hex), true, "enough for both")


func test_homes_can_need_minerals_and_products() -> void:
	var sim := _new_farm()
	var goldsmith := _new_craft()
	var coal := _new_mineral_named("coal")
	_build_hut(sim)
	sim.balance.hut_needs = HomeNeeds.new()
	sim.balance.hut_needs.minerals = {coal: 6.0}
	sim.balance.hut_needs.products = {goldsmith: 3.0}
	sim.set_stock(coal, 10)
	sim.set_stock(goldsmith, 10)
	_advance(sim, 60.0)
	_check_equal([sim.get_stock(coal), sim.get_stock(goldsmith)], [4, 7], "both used")


func test_needs_while_away_match_playing() -> void:
	# Plenty, a shortage, and idle crafts while homes are short.
	for setup: Array in [[60.0, 5, 3], [400.0, 5, 3], [400.0, 5, 0]]:
		var results: Array[Array] = []
		for is_away: bool in [false, true]:
			var sim := _new_farm_with_fields(10)
			_build_hut(sim)
			var craft := _new_craft()
			sim.craft_buildings[Vector2i(7, 7)] = FarmSim.CraftBuilding.new(craft)
			sim.craft_buildings[Vector2i(7, 7)].worker_count = setup[2]
			sim.balance.hut_needs = _new_needs(setup[0], 0.0)
			for i: int in setup[1]:
				sim.farmsteads[Vector2i.ZERO].cooldowns.append(0.0)
				sim.farmsteads[Vector2i.ZERO].worker_count += 1
			sim.food = 100
			if is_away:
				OfflineProgress.apply(sim, 3600.0)
			else:
				_advance(sim, 3600.0)
			results.append([sim.food, sim.get_product_count(craft),
					roundi(sim.get_work_speed() * 100.0)])
		_check_close(results[1][0], results[0][0], "food with %s" % [setup])
		_check_close(results[1][1], results[0][1], "products with %s" % [setup])
		_check_close(results[1][2], results[0][2], "work speed with %s" % [setup])


func test_taking_down_returns_a_share_of_what_was_spent() -> void:
	var sim := _new_farm()
	var workshop := _new_craft()
	sim.balance.building_materials = [
		_new_material(ResearchDefinition.Place.FARMSTEADS, workshop, 2, 50)]
	sim.balance.farmstead_tiers = [_new_tier(WorkplaceTier.Ability.FIELDS_PER_TRIP, 3.0)]
	var hex := Vector2i(-4, 3)
	var cost := sim.get_farmstead_cost()
	var wood_cost := sim.get_farmstead_wood_cost()
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim._products[workshop] = 50
	_check_equal(sim.buy_farmstead_at(hex), true, "built")
	_staff(sim, hex)
	var tier := sim.get_next_tier(hex)
	cost += sim.get_tier_food_cost(tier)
	wood_cost += sim.get_tier_wood_cost(tier)
	_improve(sim, hex)
	var price_before := sim.get_farmstead_cost()
	sim.food = 0
	sim.wood = 0
	_check_equal(sim.demolish(hex), true, "taken down")
	_check_equal([sim.food, sim.wood, sim.get_product_count(workshop)],
			[floori(cost * 0.2), floori(wood_cost * 0.2), 10], "a fifth of everything")
	_check_equal(sim.idle_worker_count, 1, "worker is free again")
	_check_equal(sim.get_farmstead_sites().has(hex), true, "land is free again")
	_check_equal(sim.get_farmstead_cost() < price_before, true, "the next one is cheaper again")
	_check_equal(sim.demolish(hex), false, "nothing left")
	_check_equal(sim.get_refund(hex), {}, "a rebuilt one starts from nothing")


func test_rebuilding_never_pays() -> void:
	var sim := _new_farm_with_fields(6)
	var field: Vector2i = sim.farmland.keys().back()
	sim.food = 1000
	sim.demolish(field)
	# Fields get pricier with every farmstead, the refund must not.
	sim.farmsteads[Vector2i(30, 0)] = FarmSim.GatheringPlace.new()
	_check_equal(sim.buy_farmland_at(field), true, "bought again")
	_check_equal(sim.food < 1000, true, "at a loss")
	var refund: int = sim.get_refund(field).get(&"food", 0)
	for i in 5:
		sim.farmsteads[Vector2i(40 + i, 0)] = FarmSim.GatheringPlace.new()
	_check_equal(sim.get_refund(field).get(&"food", 0), refund, "based on the price paid")


func test_some_things_can_not_be_taken_down() -> void:
	var problems := FarmSim.DemolishProblem
	var sim := _new_farm()
	_check_equal(sim.get_demolish_problem(FIELD), problems.LAST_FIELD, "last field")
	_check_equal(sim.demolish(FIELD), false, "it stays")
	_check_equal(sim.get_demolish_problem(SETTLEMENT), problems.NOTHING_THERE, "camp")
	_build_hut(sim)
	var hut: Vector2i = sim.huts.keys()[0]
	for i in sim.balance.settlement_housing:
		_hire(sim)
	_check_equal(sim.get_demolish_problem(hut), problems.NONE, "nobody lives there")
	_hire(sim)
	_check_equal(sim.demolish(hut), false, "somebody does now")
	_check_equal(sim.get_demolish_problem(hut), problems.WORKERS_NEED_ROOM, "and the reason")


func test_every_kind_of_building_can_be_taken_down() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), 4)
	var layout := StartingLayout.generate(terrain, 4, balance.minerals)
	var sim := _new_busy_settlement(terrain, layout, balance)
	sim.worker_count = 0
	for buildings: Dictionary in [sim.mines, sim.huts, sim.craft_buildings, sim.lumber_camps,
			sim.farmsteads]:
		for hex: Vector2i in buildings.keys():
			_check_equal(sim.get_refund(hex).is_empty(), false, "returns something")
			_check_equal(sim.demolish(hex), true, "taken down")
	_check_equal(sim.get_housing(), balance.settlement_housing, "only the camp is left")
	_advance(sim, 5.0)
	OfflineProgress.apply(sim, 60.0)
	sim.food = sim.get_farmstead_cost()
	_check_equal(sim.buy_farmstead_at(sim.get_farmstead_sites()[0]), true, "and it starts again")


func test_some_research_has_no_last_level() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	var research := _new_research(sim, ResearchDefinition.Effect.GROWTH_SPEED, 0.1, craft)
	research.max_level = 0
	_add_craft_building(sim, craft)
	for i in 40:
		_buy_once(sim, research)
	_check_equal(sim.get_research_level(research), 40, "far past any cap")
	_check_equal(sim.get_research_cost(research) > 1_000_000, true, "but ever more expensive")


func test_upgrades_make_one_building_faster() -> void:
	var sim := _new_sim()
	var ore := _new_mineral_named("ore")
	for hex: Vector2i in [Vector2i(4, 1), Vector2i(-4, 1)]:
		sim.mines[hex] = FarmSim.Mine.new(ore)
		sim.mines[hex].worker_count = 1
	var hex := Vector2i(4, 1)
	var plain := sim.get_output_per_minute(hex)
	_check_equal(sim.get_upgrade_level(hex), 0, "starts at 0")
	sim.food = 1_000_000
	_check_equal(sim.upgrade(hex), false, "costs its own ore, not food")
	var first_cost: int = sim.get_upgrade_cost(hex)[ore]
	for i in 50:
		sim.set_stock(ore, sim.get_upgrade_cost(hex)[ore])
		_check_equal(sim.upgrade(hex), true, "level %d" % (i + 1))
		_check_equal(sim.get_stock(ore), 0, "paid")
	_check_equal(sim.get_upgrade_cost(hex)[ore] > first_cost * 20, true, "costs grow")
	_check_equal(snappedf(sim.get_output_per_minute(hex) / plain, 0.01), 1.5, "50 levels, +50%")
	_check_equal(sim.get_output_per_minute(Vector2i(-4, 1)), plain, "only this building")
	_advance(sim, 600.0)
	_check_close(sim.get_mineral_count(ore), roundi(plain * 25.0), "dug up")
	_check_equal(sim.upgrade(sim.settlement_hex), false, "not the camp")


func test_upgrades_speed_up_gathering_while_playing_and_away() -> void:
	var trees: Array[Vector2i] = []
	for hex in HexMath.hexes_in_range(Vector2i(2, 0), 2):
		if hex != Vector2i(2, 0):
			trees.append(hex)
	for is_camp: bool in [true, false]:
		var results: Array[int] = []
		for level: int in [0, 50, 50]:
			var sim := _new_farm_with_fields(12) if not is_camp else _new_sim(_new_flat_terrain(trees))
			var hex := Vector2i.ZERO
			if is_camp:
				hex = Vector2i(2, 0)
				_add_camp(sim, hex)
			# One worker can't keep up, so speed decides.
			var workplace: FarmSim.GatheringPlace = sim.get_workplace(hex)
			workplace.cooldowns = [0.0]
			workplace.worker_count = 1
			workplace.upgrade_level = level
			_advance(sim, 60.0)
			sim.food = 0
			sim.wood = 0
			if results.size() == 2:
				OfflineProgress.apply(sim, 600.0)
			else:
				_advance(sim, 600.0)
			results.append(sim.wood if is_camp else sim.food)
		var what := "wood" if is_camp else "food"
		_check_close(results[1], roundi(results[0] * 1.5), "%s, 50 levels" % what)
		_check_close(results[2], results[1], "%s while away" % what)


func test_upgraded_farmsteads_need_fewer_workers() -> void:
	var sim := _new_farm_with_fields(12)
	var needed := sim.get_useful_worker_count(Vector2i.ZERO)
	sim.farmsteads[Vector2i.ZERO].upgrade_level = 100
	_check_equal(sim.get_useful_worker_count(Vector2i.ZERO) < needed, true, "fewer")


func test_research_from_old_saves_is_kept() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), 4)
	var layout := StartingLayout.generate(terrain, 4, balance.minerals)
	var sim := _new_busy_settlement(terrain, layout, balance)
	var data := sim.to_save_data()
	data["upgrades"] = data["research"]
	data.erase("research")
	var loaded := FarmSim.from_save_data(data, terrain, layout, balance)
	for research in balance.research:
		_check_equal(loaded.get_research_level(research), sim.get_research_level(research),
				String(research.id))


func test_every_workplace_pays_upgrades_with_what_it_makes() -> void:
	var sim := _new_sim(_new_flat_terrain([Vector2i(3, 0)]))
	var craft := _new_craft()
	var ore := _new_mineral_named("ore")
	sim.mines[Vector2i(4, 1)] = FarmSim.Mine.new(ore)
	_add_camp(sim, Vector2i(2, 0))
	var craft_hex := _add_craft_building(sim, craft)
	sim.farmsteads[Vector2i.ZERO] = FarmSim.GatheringPlace.new()
	var expected: Dictionary[Vector2i, Variant] = {
		Vector2i.ZERO: &"food", Vector2i(2, 0): &"wood", Vector2i(4, 1): ore, craft_hex: craft,
	}
	for hex in expected:
		_check_equal(sim.get_upgrade_cost(hex).keys(), [expected[hex]], "paid with")
	_check_equal(sim.get_upgrade_cost(sim.huts.keys()[0]), {}, "homes have tiers instead")


func test_upgrades_survive_saving_and_count_when_taken_down() -> void:
	var sim := _new_farm()
	sim.food = 1000
	sim.wood = 1000
	sim.upgrade(Vector2i.ZERO)
	sim.upgrade(Vector2i.ZERO)
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	var loaded := FarmSim.from_save_data(JSON.to_native(JSON.from_native(sim.to_save_data())),
			sim._terrain, layout, sim.balance)
	_check_equal(loaded.get_upgrade_level(Vector2i.ZERO), 2, "kept")
	var spent := 1000 - sim.food
	_check_equal(loaded.get_refund(Vector2i.ZERO).get(&"food", 0) >= floori(spent * 0.2), true,
			"part of the price comes back")


func test_buying_several_levels_at_once() -> void:
	var sim := _new_sim()
	var ore := _new_mineral_named("ore")
	var hex := Vector2i(4, 1)
	sim.mines[hex] = FarmSim.Mine.new(ore)
	var costs: Array[int] = []
	for level in 12:
		costs.append(sim._get_upgrade_cost_at(level, hex)[ore])
	var sum := func(count: int) -> int:
		var total := 0
		for i in count:
			total += costs[i]
		return total
	sim.set_stock(ore, sum.call(7))
	_check_equal(sim.plan_upgrades(hex, BuyAmount.levels(5)),
			{"levels": 5, "cost": {ore: sum.call(5)}}, "five, priced level by level")
	_check_equal(sim.plan_upgrades(hex, BuyAmount.levels(10)).levels, 7, "ten, but only 7 paid")
	_check_equal(sim.plan_upgrades(hex, BuyAmount.as_many_as_possible()).levels, 7, "max")
	# Half the stock pays for exactly as many levels as fit in that half.
	var half_levels := 0
	while sum.call(half_levels + 1) <= floori(sum.call(7) * 0.5):
		half_levels += 1
	_check_equal(sim.plan_upgrades(hex, BuyAmount.share_of_stock(0.5)).levels, half_levels,
			"half the stock")
	_check_equal(sim.buy_upgrades(hex, BuyAmount.levels(5)), 5, "bought")
	_check_equal([sim.get_upgrade_level(hex), sim.get_stock(ore)],
			[5, sum.call(7) - sum.call(5)], "levels and stock")
	_check_equal(sim.get_refund(hex), {ore: floori(sum.call(5) * 0.2)}, "all of it counts")
	sim.set_stock(ore, 0)
	_check_equal(sim.buy_upgrades(hex, BuyAmount.as_many_as_possible()), 0, "nothing to spend")
	_check_equal(sim.plan_upgrades(SETTLEMENT, BuyAmount.levels(5)).levels, 0, "not a workplace")


func test_buying_research_stops_at_its_last_level() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	var capped := _new_research(sim, ResearchDefinition.Effect.HUT_HOUSING, 1.0, craft)
	capped.max_level = 3
	_check_equal(sim.plan_research(capped, BuyAmount.levels(1)).levels, 0, "not known yet")
	_add_craft_building(sim, craft)
	sim.set_stock(craft, 1_000_000)
	_check_equal(sim.buy_research_levels(capped, BuyAmount.levels(10)), 3, "only up to 3")
	_check_equal(sim.buy_research_levels(capped, BuyAmount.as_many_as_possible()), 0, "done")
	var endless := _new_research(sim, ResearchDefinition.Effect.GROWTH_SPEED, 0.1, craft)
	endless.max_level = 0
	var stock := sim.get_stock(craft)
	var bought := sim.buy_research_levels(endless, BuyAmount.share_of_stock(0.1))
	_check_equal(bought > 3, true, "several at once")
	_check_equal(stock - sim.get_stock(craft) <= stock * 0.1, true, "no more than a tenth")
	_check_equal(sim.get_research_level(endless), bought, "levels")


func test_buying_max_ends_even_with_huge_stocks() -> void:
	var sim := _new_sim()
	sim.mines[Vector2i(4, 1)] = FarmSim.Mine.new(_new_mineral_named("ore"))
	sim.balance.upgrade_cost_growth = 1.0
	sim.set_stock(sim.mines[Vector2i(4, 1)].mineral, 2_000_000_000)
	_check_equal(sim.buy_upgrades(Vector2i(4, 1), BuyAmount.as_many_as_possible()),
			FarmSim.MAX_LEVELS_AT_ONCE, "stops at the limit")


func test_climate_comes_in_bands_from_top_to_bottom() -> void:
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), 4)
	var climates := TerrainMap.Climate
	var counts: Dictionary[TerrainMap.Climate, int] = {}
	var rows: Dictionary[TerrainMap.Climate, Array] = {}
	for hex in terrain.soil.keys() + terrain.mountains.keys():
		var climate := terrain.get_climate(hex)
		counts[climate] = counts.get(climate, 0) + 1
		rows.get_or_add(climate, []).append(hex.y)
	for climate: TerrainMap.Climate in climates.values():
		_check_equal(counts.get(climate, 0) > 50, true, "a third or so is %d" % climate)
	_check_equal(rows[climates.COLD].max() < rows[climates.TEMPERATE].min(), true, "cold on top")
	_check_equal(rows[climates.TEMPERATE].max() < rows[climates.HOT].min(), true, "hot below")
	var loaded := TerrainMap.from_save_data(JSON.to_native(JSON.from_native(terrain.to_save_data())))
	for hex in terrain.soil:
		if loaded.get_climate(hex) != terrain.get_climate(hex):
			_check_equal(loaded.get_climate(hex), terrain.get_climate(hex), "same after loading")
			break


func test_cold_homes_burn_more_and_neighbours_warm_them() -> void:
	var sim := _new_sim()
	sim.balance.cold_heating = 2.0
	sim.balance.hot_heating = 0.5
	sim.balance.home_warmth = 0.1
	sim.balance.camp_warmth = 0.25
	var coal := _new_mineral_named("coal")
	sim.balance.hut_needs = _new_needs(30.0, 10.0)
	sim.balance.hut_needs.minerals = {coal: 4.0}
	var cold := Vector2i(4, -5)
	var hot := Vector2i(-1, 5)
	_check_equal([sim.get_climate(cold), sim.get_climate(hot), sim.get_climate(Vector2i(3, 0))],
			[TerrainMap.Climate.COLD, TerrainMap.Climate.HOT, TerrainMap.Climate.TEMPERATE],
			"the test land has all three")
	sim.huts[cold] = 0
	_check_equal(sim.get_home_needs_at(cold, 0), {&"food": 30.0, &"wood": 20.0, coal: 8.0},
			"cold burns twice the fuel, eats the same")
	_check_equal(sim.get_home_needs_at(hot, 0)[&"wood"], 5.0, "hot burns half")
	sim.huts[cold + Vector2i(1, 0)] = 0
	sim.craft_buildings[cold + Vector2i(-1, 0)] = FarmSim.CraftBuilding.new(_new_craft())
	sim.craft_buildings[cold + Vector2i(-1, 0)].definition.warmth = 0.3
	_check_equal(snappedf(sim.get_home_needs_at(cold, 0)[&"wood"], 0.01), 12.0,
			"a home and a smelter next door: 40% less")
	for neighbor in HexMath.neighbors(cold):
		sim.craft_buildings[neighbor] = sim.craft_buildings[cold + Vector2i(-1, 0)]
	_check_equal(snappedf(sim.get_home_needs_at(cold, 0)[&"wood"], 0.01), 6.0, "never below 30%")
	_check_equal(snappedf(sim.get_all_home_needs()[&"wood"], 0.01),
			snappedf(6.0 + sim.get_home_needs_at(cold + Vector2i(1, 0), 0)[&"wood"], 0.01),
			"all homes add up")


func test_fields_grow_faster_where_it_is_hot() -> void:
	var sim := _new_sim()
	sim.balance.cold_growth = 0.5
	sim.balance.hot_growth = 2.0
	var cold := Vector2i(1, -5)
	var hot := Vector2i(-1, 5)
	_check_equal(sim.get_field_grow_seconds(cold), sim.get_grow_seconds() * 2.0, "cold")
	_check_equal(sim.get_field_grow_seconds(hot), sim.get_grow_seconds() / 2.0, "hot")
	for field: Vector2i in [cold, hot]:
		sim.farmland[field] = 0.0
		sim.farmsteads[field + Vector2i(1, 0)] = FarmSim.GatheringPlace.new()
	_advance(sim, sim.get_grow_seconds() / 2.0 + TICK)
	_check_equal(sim.is_ripe(hot), true, "hot one ripe")
	_check_equal(snappedf(sim.farmland[cold], 0.05), 0.25, "cold one a quarter grown")


func test_fields_left_alone_grow_by_climate_while_away() -> void:
	var sim := _new_sim()
	sim.balance.cold_growth = 0.5
	var cold := Vector2i(4, -5)
	sim.farmland[cold] = 0.0
	sim.farmsteads[cold + Vector2i(1, 0)] = FarmSim.GatheringPlace.new()
	OfflineProgress.apply(sim, sim.get_grow_seconds() / 2.0)
	_check_equal(snappedf(sim.farmland[cold], 0.01), 0.25, "half the speed")


func test_climate_while_away_matches_playing() -> void:
	var results: Array[Array] = []
	for is_away: bool in [false, true]:
		var sim := _new_sim()
		sim.balance.cold_growth = 0.5
		sim.balance.hot_growth = 2.0
		sim.balance.cold_heating = 3.0
		sim.balance.hut_needs = _new_needs(0.0, 30.0)
		sim.huts[Vector2i(1, -5)] = 0
		sim.huts[Vector2i(-1, 5)] = 0
		var farmstead := Vector2i(0, 4)
		sim.farmsteads[farmstead] = FarmSim.GatheringPlace.new()
		sim.farmsteads[farmstead].cooldowns = [0.0, 0.0]
		sim.farmsteads[farmstead].worker_count = 2
		sim.worker_count = 2
		for hex in HexMath.hexes_in_range(farmstead, 2):
			if hex != farmstead and sim._terrain.soil.has(hex):
				sim.farmland[hex] = 0.0
		sim.wood = 5000
		if is_away:
			OfflineProgress.apply(sim, 1800.0)
		else:
			_advance(sim, 1800.0)
		results.append([sim.food, sim.wood])
	_check_close(results[1][0], results[0][0], "food from mixed climates")
	_check_close(results[1][1], results[0][1], "wood burnt")


## A farmstead far from the camp with slow carriers, on open test land.
func _new_carried_farm(load: int) -> FarmSim:
	var sim := _new_farm_with_fields(6)
	sim.balance.carrier_load = load
	sim.balance.carrier_speed = 1.0
	sim.balance.road_speed = 3.0
	sim.balance.road_wear = 6.0
	_staff(sim, Vector2i.ZERO)
	return sim


func test_goods_count_only_once_carried_to_the_camp() -> void:
	var sim := _new_carried_farm(10)
	var place := sim.get_workplace(Vector2i.ZERO)
	sim.find_ways()
	_check_equal(place.way.front(), Vector2i.ZERO, "way starts at the farmstead")
	_check_equal(place.way.back(), SETTLEMENT, "and ends at the camp")
	_check_equal(place.way.size(), HexMath.distance(Vector2i.ZERO, SETTLEMENT) + 1, "straight")
	for field in sim.farmland:
		sim.farmland[field] = 1.0
	sim.food = 0
	_advance(sim, sim.get_harvest_seconds() + TICK)
	_check_equal(sim.food, 0, "nothing in stock yet")
	_check_equal(sim.get_goods_on_the_way().get(&"food", 0) > 0, true, "but on the way")
	_advance(sim, place.trip_seconds + TICK)
	_check_equal(sim.food > 0 and sim.food <= 10, true, "one load arrived: %d" % sim.food)


func test_a_full_store_makes_workers_wait() -> void:
	var sim := _new_carried_farm(2)
	sim.balance.store_loads = 2
	# Nowhere to go: the camp is walled in.
	for neighbor in HexMath.neighbors(SETTLEMENT):
		sim.farmsteads[neighbor] = FarmSim.GatheringPlace.new()
	sim.find_ways()
	for field in sim.farmland:
		sim.farmland[field] = 1.0
	_advance(sim, 30.0)
	_check_equal(sim.get_stored(Vector2i.ZERO), 4, "store full")
	_check_equal(sim.get_carried_per_minute(Vector2i.ZERO), 0.0, "no way, nothing carried")
	_check_equal(sim.get_output_per_minute(Vector2i.ZERO), 0.0, "shown as nothing")
	_check_equal(sim.food, 0, "and nothing arrives")


func test_carriers_wear_roads_that_make_them_faster() -> void:
	var sim := _new_carried_farm(1)
	sim.find_ways()
	var place := sim.get_workplace(Vector2i.ZERO)
	var slow := place.trip_seconds
	for field in sim.farmland:
		sim.farmland[field] = 1.0
	_advance(sim, 120.0)
	var inner := place.way.slice(1, place.way.size() - 1)
	_check_equal(inner.all(func(hex: Vector2i) -> bool: return sim.transport.roads.has(hex)),
			true, "the way became road")
	_check_equal(sim.transport.roads.has(Vector2i.ZERO), false, "but not the buildings")
	_check_equal(place.trip_seconds < slow * 0.6, true, "and faster")
	# Nobody walks any more: the road fades.
	sim.unassign_worker(Vector2i.ZERO)
	sim.farmsteads.erase(Vector2i.ZERO)
	_advance(sim, sim.balance.road_fade_minutes * 60.0 * 4.0)
	_check_equal(sim.transport.roads.is_empty(), true, "roads fade without traffic")


func test_ways_join_existing_roads() -> void:
	var sim := _new_sim()
	for hex: Vector2i in [Vector2i(0, -4), Vector2i(0, -3), Vector2i(0, -2), Vector2i(0, -1)]:
		sim.transport.roads[hex] = true
	sim.farmsteads[Vector2i(1, 0)] = FarmSim.GatheringPlace.new()
	sim.find_ways()
	var way := sim.get_workplace(Vector2i(1, 0)).way
	_check_equal(way.has(Vector2i(0, -1)), true, "joins the road next door: %s" % [way])


func test_ways_avoid_buildings_and_mountains_but_cross_the_town() -> void:
	var terrain := _new_flat_terrain()
	for hex: Vector2i in [Vector2i(0, -2), Vector2i(1, -2), Vector2i(-1, -2), Vector2i(2, -3),
			Vector2i(-2, -2)]:
		terrain.soil.erase(hex)
		terrain.mountains[hex] = true
	var sim := _new_sim(terrain)
	sim.farmsteads[Vector2i(0, 0)] = FarmSim.GatheringPlace.new()
	sim.huts[Vector2i(0, -4)] = 0
	sim.find_ways()
	var way := sim.get_workplace(Vector2i(0, 0)).way
	_check_equal(way.is_empty(), false, "found a way around")
	_check_equal(way.any(func(hex: Vector2i) -> bool: return terrain.mountains.has(hex)), false,
			"no mountains")


func test_carrier_research_carries_more() -> void:
	var sim := _new_carried_farm(10)
	sim.find_ways()
	var plain := sim.get_carried_per_minute(Vector2i.ZERO)
	_research_once(sim, ResearchDefinition.Effect.CARRIER_LOAD, 1.0)
	_check_equal(snappedf(sim.get_carried_per_minute(Vector2i.ZERO) / plain, 0.01), 2.0, "load")
	_research_once(sim, ResearchDefinition.Effect.CARRIER_SPEED, 1.0)
	sim.find_ways()
	_check_equal(snappedf(sim.get_carried_per_minute(Vector2i.ZERO) / plain, 0.01), 4.0, "speed")


func test_roads_and_goods_on_the_way_survive_saving() -> void:
	var sim := _new_carried_farm(3)
	for field in sim.farmland:
		sim.farmland[field] = 1.0
	_advance(sim, 40.0)
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	var loaded := FarmSim.from_save_data(JSON.to_native(JSON.from_native(sim.to_save_data())),
			sim._terrain, layout, sim.balance)
	_check_equal(loaded.transport.roads, sim.transport.roads, "roads")
	_check_equal(loaded.get_goods_on_the_way(), sim.get_goods_on_the_way(), "goods on the way")
	_check_equal(snappedf(loaded.transport.get_wear(Vector2i(0, -2)), 0.001),
			snappedf(sim.transport.get_wear(Vector2i(0, -2)), 0.001), "wear")


func test_carriers_while_away_match_playing() -> void:
	var results: Array[Array] = []
	for is_away: bool in [false, true]:
		var sim := _new_carried_farm(4)
		_staff(sim, Vector2i.ZERO)
		if is_away:
			OfflineProgress.apply(sim, 1800.0)
		else:
			_advance(sim, 1800.0)
		results.append([sim.food, sim.transport.roads.size()])
	_check_close(results[1][0], results[0][0], "food limited by the carrier", 0.1)
	_check_equal(results[1][1], results[0][1], "the same roads")


## A farm with a patch of forest east of the farmstead and huts unlocked.
func _new_hunting_sim() -> FarmSim:
	var forest: Array[Vector2i] = [Vector2i(4, -1), Vector2i(4, 0), Vector2i(5, -1), Vector2i(5, -2),
			Vector2i(3, 1), Vector2i(4, -2)]
	var sim := _new_farm(_new_flat_terrain(forest))
	sim.balance.hunting_reach = 2
	sim.balance.hunt_seconds = 10.0
	sim.balance.food_per_animal = 12
	sim.balance.game_per_forest = 3
	sim.balance.game_regrow_seconds = 120.0
	sim.balance.cabin_base_cost = 300
	sim.balance.cabin_base_wood_cost = 40
	sim.balance.cabin_cost_growth = 3.0
	sim.balance.carrier_load = 30
	return sim


func test_hunters_cabins_need_huts_and_a_forest_nearby() -> void:
	var sim := _new_hunting_sim()
	sim.food = 100_000
	sim.wood = 100_000
	var cabin := Vector2i(3, -1)
	_check_equal(sim.buy_cabin_at(cabin), false, "not before the first lumber camp")
	sim.lumber_camps[Vector2i(-5, 5)] = FarmSim.GatheringPlace.new()
	_check_equal(sim.can_place_cabin(Vector2i(-3, -1)), false, "not without forest in reach")
	_check_equal(sim.can_place_cabin(Vector2i(4, 0)), false, "not on a forest")
	var cost := [sim.get_cabin_cost(), sim.get_cabin_wood_cost()]
	_check_equal(sim.buy_cabin_at(cabin), true, "built")
	_check_equal([sim.get_cabin_cost(), sim.get_cabin_wood_cost()], [cost[0] * 3, cost[1] * 3],
			"the next one 3 times pricier")
	_check_equal(sim.get_outposts().has(cabin), true, "its carrier brings the food")


func test_hunting_thins_out_the_game_which_comes_back() -> void:
	var sim := _new_hunting_sim()
	sim.lumber_camps[Vector2i(-5, 5)] = FarmSim.GatheringPlace.new()
	sim.food = 100_000
	sim.wood = 100_000
	var cabin := Vector2i(3, -1)
	sim.buy_cabin_at(cabin)
	var grounds := sim.get_hunting_grounds(cabin)
	_check_equal(grounds.size(), 6, "all six forests in reach")
	_staff(sim, cabin)
	_staff(sim, cabin)
	sim.food = 0
	_advance(sim, 60.0)
	var hunted := 0.0
	for forest in grounds:
		hunted += sim.balance.game_per_forest - sim.get_game(forest)
	# Hunters start with a full wait, like other workers: 5 hunts each.
	_check_equal(hunted >= 9.9, true, "two hunters took 10 animals in a minute: %f" % hunted)
	_advance(sim, 600.0)
	var made := sim.get_made_per_minute(cabin)
	_check_near(made, sim.get_game_growth_per_second(cabin) * 60.0 * 12.0,
			"in the long run as much as the game comes back")
	_check_near(sim.get_game_growth_per_second(cabin), 6.0 / 120.0, "six forests, 120 s each")
	_check_equal(sim.get_useful_worker_count(cabin), 1, "one hunter is enough for that")
	sim.unassign_worker(cabin)
	sim.unassign_worker(cabin)
	_advance(sim, 120.0 * 3.0 + 1.0)
	for forest in grounds:
		_check_near(sim.get_game(forest), 3.0, "the game came back at %s" % forest)
	sim.game[grounds[0]] = 0.0
	sim.forests.erase(grounds[0])
	sim.tick(1.0)
	_check_equal(sim.game.has(grounds[0]), false, "a cleared forest keeps no game")


func test_cabins_sharing_a_forest_share_its_game() -> void:
	var sim := _new_hunting_sim()
	sim.lumber_camps[Vector2i(-5, 5)] = FarmSim.GatheringPlace.new()
	sim.food = 100_000
	sim.wood = 100_000
	sim.buy_cabin_at(Vector2i(3, -1))
	var alone := sim.get_game_growth_per_second(Vector2i(3, -1))
	sim.food = 100_000
	sim.wood = 100_000
	_check_equal(sim.buy_cabin_at(Vector2i(5, 0)), true, "a second cabin")
	_check_equal(sim.get_game_growth_per_second(Vector2i(3, -1)) < alone, true, "less for each")


func test_hunting_while_away_matches_playing() -> void:
	var results: Array[float] = []
	for is_away: bool in [false, true]:
		var sim := _new_hunting_sim()
		sim.lumber_camps[Vector2i(-5, 5)] = FarmSim.GatheringPlace.new()
		sim.food = 100_000
		sim.wood = 100_000
		sim.buy_cabin_at(Vector2i(3, -1))
		sim.unassign_worker(Vector2i.ZERO)
		_staff(sim, Vector2i(3, -1))
		_staff(sim, Vector2i(3, -1))
		_advance(sim, 600.0)
		sim.food = 0
		if is_away:
			OfflineProgress.apply(sim, 1800.0)
		else:
			_advance(sim, 1800.0)
		results.append(float(sim.food))
	_check_close(results[1], results[0], "hunted food", 0.1)


func test_hunting_cabins_and_game_survive_saving() -> void:
	var sim := _new_hunting_sim()
	sim.lumber_camps[Vector2i(-5, 5)] = FarmSim.GatheringPlace.new()
	sim.food = 100_000
	sim.wood = 100_000
	sim.buy_cabin_at(Vector2i(3, -1))
	_staff(sim, Vector2i(3, -1))
	_advance(sim, 30.0)
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	var loaded := FarmSim.from_save_data(JSON.to_native(JSON.from_native(sim.to_save_data())),
			sim._terrain, layout, sim.balance)
	_check_equal(loaded.hunting_cabins.keys(), sim.hunting_cabins.keys(), "the cabin")
	_check_equal(loaded.hunting_cabins[Vector2i(3, -1)].worker_count, 1, "its hunter")
	_check_equal(_find_difference(loaded.game, sim.game, "game"), "", "the game left")


func _new_capped_sim() -> FarmSim:
	var sim := _new_farm()
	sim.balance.food_storage = 100
	sim.balance.wood_storage = 50
	sim.balance.mineral_storage = 20
	sim.balance.product_storage = 10
	sim.balance.storehouse_storage_growth = 2.0
	return sim


func test_each_resource_has_its_own_cap() -> void:
	var sim := _new_capped_sim()
	var ore := _new_mineral_named("ore")
	ore.storage_scale = 3.0
	var tools := _new_craft()
	_check_equal([sim.get_storage(&"food"), sim.get_storage(&"wood"), sim.get_storage(ore),
			sim.get_storage(tools)], [100, 50, 60, 10], "caps")
	sim.food = 95
	_check_equal(sim.add_to_stock(&"food", 20), 5, "only what fits")
	_check_equal(sim.food, 100, "full")
	sim.wood = 0
	_check_equal(sim.add_to_stock(&"wood", 20), 20, "wood has its own room")
	sim.food = 500
	_check_equal(sim.add_to_stock(&"food", 1), 0, "above the cap, nothing more")
	_check_equal(sim.food, 500, "but nothing taken away")


func test_full_camp_loses_what_arrives() -> void:
	var sim := _new_capped_sim()
	_staff(sim, Vector2i.ZERO)
	sim.food = 99
	for field in sim.farmland:
		sim.farmland[field] = 1.0
	_advance(sim, 10.0)
	_check_equal(sim.food, 100, "stops at the cap")
	_check_equal(sim.get_goods_on_the_way().is_empty(), true, "carriers aren't stuck")
	sim.food = 99
	sim.farmland[FIELD] = 1.0
	sim.harvest(FIELD)
	_check_equal(sim.food, 100, "clicks too")


func test_full_product_stops_its_craft_building() -> void:
	var sim := _new_capped_sim()
	var craft := _new_craft()
	var hex := _add_craft_building(sim, craft)
	sim.food = 100
	sim.wood = 50
	sim.set_stock(craft, 10)
	_check_equal(sim.can_craft(hex), false, "no room for planks")
	var wood := sim.wood
	sim.craft_buildings[hex].worker_count = 5
	_advance(sim, 60.0)
	_check_equal(sim.wood, wood, "so it uses nothing")


func test_storehouses_raise_every_cap() -> void:
	var sim := _new_capped_sim()
	var ore := _new_mineral_named("ore")
	_build_hut(sim)
	sim.food = sim.get_storehouse_cost()
	sim.wood = sim.get_storehouse_wood_cost()
	var hex := sim.get_village_sites()[0]
	_check_equal(sim.buy_storehouse_at(hex), true, "built in the village")
	_check_equal([sim.get_storage(&"food"), sim.get_storage(ore)], [200, 40], "twice")
	var next_to_storehouse_only := func(site: Vector2i) -> bool:
		return HexMath.distance(site, hex) == 1 and HexMath.distance(site, SETTLEMENT) > 1 \
				and sim.huts.keys().all(func(hut: Vector2i) -> bool:
					return HexMath.distance(site, hut) > 1)
	_check_equal(sim.get_village_sites().any(next_to_storehouse_only), true,
			"the village grows from it")
	_check_equal(sim.demolish(hex), true, "can be taken down")
	_check_equal(sim.get_storage(&"food"), 100, "caps fall back")


func test_a_full_camp_can_always_afford_the_next_storehouse() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	_check_equal(balance.storehouse_cost_growth <= balance.storehouse_storage_growth, true,
			"costs grow no faster than caps")
	_check_equal(balance.storehouse_base_cost <= balance.food_storage, true, "food")
	_check_equal(balance.storehouse_base_wood_cost <= balance.wood_storage, true, "wood")


func test_the_town_is_paved_and_never_worn() -> void:
	var sim := _new_carried_farm(1)
	sim.balance.road_wear = 1.0
	for hex: Vector2i in [Vector2i(0, -1), Vector2i(0, -2), Vector2i(0, -3), Vector2i(0, -4)]:
		sim.huts[hex] = 0
	sim.find_ways()
	var place := sim.get_workplace(Vector2i.ZERO)
	_check_equal(snappedf(place.trip_seconds, 0.001), snappedf(
			5.0 / sim.balance.road_speed / sim.get_carrier_speed(), 0.001),
			"as fast as road through the town, camp included")
	for field in sim.farmland:
		sim.farmland[field] = 1.0
	_advance(sim, 60.0)
	_check_equal(sim.transport.roads.is_empty(), true, "no road inside the town")


func test_storage_survives_saving_and_old_saves_load() -> void:
	var sim := _new_capped_sim()
	_build_hut(sim)
	sim.storehouses[sim.get_village_sites()[0]] = true
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	var data: Dictionary = JSON.to_native(JSON.from_native(sim.to_save_data()))
	var loaded := FarmSim.from_save_data(data, sim._terrain, layout, sim.balance)
	_check_equal(loaded.storehouses, sim.storehouses, "storehouses")
	data.erase("storehouses")
	_check_equal(FarmSim.from_save_data(data, sim._terrain, layout, sim.balance).storehouses,
			{} as Dictionary[Vector2i, bool], "none in older saves")


func _new_discovery(knowledge: int, prerequisites: Array[DiscoveryDefinition] = []
		) -> DiscoveryDefinition:
	var discovery := DiscoveryDefinition.new()
	discovery.id = StringName("discovery_%d" % randi())
	discovery.knowledge_cost = knowledge
	discovery.prerequisites = prerequisites
	return discovery


func _new_knowing_sim() -> FarmSim:
	var sim := _new_farm()
	sim.balance.knowledge_source = _new_craft()
	return sim


func test_discoveries_cost_knowledge_and_need_what_comes_first() -> void:
	var sim := _new_knowing_sim()
	var planks := _new_craft()
	var first := _new_discovery(30)
	first.product_costs = {planks: 5}
	var second := _new_discovery(50, [first])
	sim.balance.discoveries = [first, second]
	sim.set_stock(sim.balance.knowledge_source, 1000)
	_check_equal(sim.is_discovery_available(second), false, "needs the first")
	_check_equal(sim.can_discover(first), false, "no planks")
	sim.set_stock(planks, 5)
	_check_equal(sim.discover(first), true, "made")
	_check_equal([sim.get_knowledge(), sim.get_stock(planks)], [970, 0], "paid")
	_check_equal(sim.discover(first), false, "only once")
	_check_equal(sim.is_discovery_available(second), true, "opens the next")
	_check_equal(sim.discover(_new_discovery(1)), false, "only listed ones")


func test_discoveries_gate_tiers_and_craft_buildings() -> void:
	var sim := _new_knowing_sim()
	_build_hut(sim)
	var carpentry := _new_discovery(10)
	var smelting := _new_discovery(10)
	sim.balance.discoveries = [carpentry, smelting]
	var house := _new_home(7, {})
	house.discovery = carpentry
	sim.balance.homes = [house]
	var smelter := _new_craft()
	smelter.discovery = smelting
	var hut: Vector2i = sim.huts.keys()[0]
	_check_equal(sim.get_next_tier(hut), null, "no houses yet")
	_check_equal(sim.is_craft_known(smelter), false, "no smelter yet")
	sim.set_stock(sim.balance.knowledge_source, 100)
	sim.discover(carpentry)
	_check_equal(sim.get_next_tier(hut), house, "houses now")
	_check_equal(sim.is_craft_known(smelter), false, "still no smelter")
	sim.discover(smelting)
	_check_equal(sim.is_craft_known(smelter), true, "smelter now")


func test_exploring_teaches() -> void:
	var sim := _new_knowing_sim()
	sim.balance.ruins_knowledge = 10
	sim.balance.ruins_reward_growth = 3.0
	sim.balance.cave_knowledge = 15
	sim.balance.new_climate_knowledge = 60
	for i in 2:
		var ruin := Vector2i(-3 + i, 3)
		sim.ruins[ruin] = true
		sim.revealed[ruin] = true
		_hire(sim)
		sim.explore_ruins(ruin)
	_check_equal(sim.get_knowledge(), 40, "10, then 30")
	var cave := Vector2i(4, 1)
	sim._caves[cave] = _new_mineral_named("ore")
	sim.revealed[cave] = true
	sim.food = 100_000
	sim.balance.mining_equipment = null
	sim.explore_cave(cave)
	_check_equal(sim.get_knowledge(), 55, "a cave")
	# The test land is cold at the top, temperate in the middle, hot below.
	var hot := Vector2i(-1, 5)
	sim.farmsteads[hot + Vector2i(1, -1)] = FarmSim.GatheringPlace.new()
	sim.food = 100_000
	_check_equal(sim.buy_farmland_at(hot) or sim.buy_farmland_at(hot + Vector2i(0, -1)), true, "field")
	_check_equal(sim.get_knowledge(), 115, "first building in the hot band")
	sim.buy_farmland_at(hot + Vector2i(1, -1) + Vector2i(1, 0))
	_check_equal(sim.get_knowledge(), 115, "only the first")


func test_old_saves_keep_what_they_built() -> void:
	var sim := _new_knowing_sim()
	_build_hut(sim)
	var carpentry := _new_discovery(10)
	var architecture := _new_discovery(10, [carpentry])
	sim.balance.discoveries = [carpentry, architecture]
	var house := _new_home(7, {})
	house.discovery = carpentry
	var manor := _new_home(15, {})
	manor.discovery = architecture
	sim.balance.homes = [house, manor]
	sim.huts[sim.huts.keys()[0]] = 2
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	var data: Dictionary = JSON.to_native(JSON.from_native(sim.to_save_data()))
	data.erase("discoveries")
	var loaded := FarmSim.from_save_data(data, sim._terrain, layout, sim.balance)
	_check_equal([loaded.is_discovered(carpentry), loaded.is_discovered(architecture)],
			[true, true], "a manor means both")
	sim._discoveries[carpentry] = true
	data = JSON.to_native(JSON.from_native(sim.to_save_data()))
	loaded = FarmSim.from_save_data(data, sim._terrain, layout, sim.balance)
	_check_equal([loaded.is_discovered(carpentry), loaded.is_discovered(architecture)],
			[true, false], "newer saves keep exactly what was made")
	_check_equal(loaded.settled_climates, sim.settled_climates, "settled climates")


func test_discoveries_show_next_to_what_is_made() -> void:
	var sim := _new_knowing_sim()
	var near := _new_discovery(10)
	near.grid_hex = Vector2i(1, 0)
	var far := _new_discovery(10, [near])
	far.grid_hex = Vector2i(2, 0)
	sim.balance.discoveries = [near, far]
	_check_equal([sim.is_discovery_revealed(near), sim.is_discovery_revealed(far)],
			[true, false], "only what touches the camp at first")
	sim.set_stock(sim.balance.knowledge_source, 10)
	sim.discover(near)
	_check_equal(sim.is_discovery_revealed(far), true, "its neighbour shows once made")


func _find_hex_in(sim: FarmSim, climate: TerrainMap.Climate) -> Vector2i:
	for hex in sim._terrain.soil:
		if sim.get_climate(hex) == climate and sim._is_free(hex):
			return hex
	return Vector2i(-99, -99)


func test_some_discoveries_need_something_on_the_map() -> void:
	var sim := _new_knowing_sim()
	var places := {
		DiscoveryDefinition.Place.HOME_IN_COLD: func() -> void:
			sim.huts[_find_hex_in(sim, TerrainMap.Climate.COLD)] = 0,
		DiscoveryDefinition.Place.FIELD_IN_HOT: func() -> void:
			sim.farmland[_find_hex_in(sim, TerrainMap.Climate.HOT)] = 0.0,
		DiscoveryDefinition.Place.FIELD_BY_MOUNTAIN: func() -> void:
			var mountain := _find_hex_in(sim, TerrainMap.Climate.TEMPERATE)
			sim._terrain.soil.erase(mountain)
			sim._terrain.mountains[mountain] = true
			for neighbor in HexMath.neighbors(mountain):
				if sim._is_free(neighbor):
					sim.farmland[neighbor] = 0.0
					break,
	}
	for place: DiscoveryDefinition.Place in places:
		var discovery := _new_discovery(10)
		discovery.needs_place = place
		sim.balance.discoveries = [discovery]
		sim.set_stock(sim.balance.knowledge_source, 10)
		_check_equal(sim.can_discover(discovery), false, "not before the place exists: %d" % place)
		_check_equal(sim.is_discovery_revealed(discovery), true, "but shown as a preview")
		# The same kind of thing in the wrong place doesn't count.
		var temperate := _find_hex_in(sim, TerrainMap.Climate.TEMPERATE)
		sim.huts[temperate] = 0
		_check_equal(sim.can_discover(discovery), false, "not in the wrong place: %d" % place)
		sim.huts.erase(temperate)
		places[place].call()
		_check_equal(sim.can_discover(discovery), true, "once it stands: %d" % place)


func test_place_discoveries_change_their_land() -> void:
	var sim := _new_knowing_sim()
	var cold := _find_hex_in(sim, TerrainMap.Climate.COLD)
	var temperate := _find_hex_in(sim, TerrainMap.Climate.TEMPERATE)
	var hot := _find_hex_in(sim, TerrainMap.Climate.HOT)
	var mountain: Vector2i = HexMath.neighbors(temperate).filter(
			func(hex: Vector2i) -> bool: return sim._is_free(hex))[0]
	sim._terrain.soil.erase(mountain)
	sim._terrain.mountains[mountain] = true
	var plain := Vector2i(-99, -99)
	for hex in sim._terrain.soil:
		if not sim.is_by_mountain(hex) and sim.get_climate(hex) == TerrainMap.Climate.TEMPERATE:
			plain = hex
			break
	var before := [sim.get_heating_factor(cold), sim.get_heating_factor(temperate),
			sim.get_field_grow_seconds(hot), sim.get_field_grow_seconds(temperate),
			sim.get_food_per_harvest(temperate), sim.get_food_per_harvest(plain)]
	for effect: DiscoveryDefinition.Effect in [DiscoveryDefinition.Effect.COLD_HEATING,
			DiscoveryDefinition.Effect.HOT_GROWTH, DiscoveryDefinition.Effect.MOUNTAIN_FIELD_FOOD]:
		var discovery := _new_discovery(0)
		discovery.effect = effect
		discovery.effect_amount = 0.5 if effect == DiscoveryDefinition.Effect.HOT_GROWTH else 1.0
		if effect == DiscoveryDefinition.Effect.COLD_HEATING:
			discovery.effect_amount = 0.4
		sim._discoveries[discovery] = true
	_check_near(sim.get_heating_factor(cold), before[0] * 0.6, "cold homes burn less")
	_check_near(sim.get_heating_factor(temperate), before[1], "others don't")
	_check_near(sim.get_field_grow_seconds(hot), before[2] / 1.5, "hot fields grow faster")
	_check_near(sim.get_field_grow_seconds(temperate), before[3], "others don't")
	_check_equal(sim.get_food_per_harvest(temperate), before[4] + 1, "a field by a mountain")
	_check_equal(sim.get_food_per_harvest(plain), before[5], "others don't")


func _new_landmark_map(map_seed := 11) -> Array:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 1024), map_seed)
	var layout := StartingLayout.generate(terrain, map_seed, balance.minerals,
			balance.landmarks, balance.landmarks.size())
	return [terrain, layout, balance]


func _find_landmark(layout: StartingLayout, effect: LandmarkDefinition.Effect) -> Vector2i:
	for hex in layout.landmarks:
		if layout.landmarks[hex].effect == effect:
			return hex
	return Vector2i(-999, -999)


func _find_landmark_named(layout: StartingLayout, id: StringName) -> Vector2i:
	for hex in layout.landmarks:
		if layout.landmarks[hex].id == id:
			return hex
	return Vector2i(-999, -999)


func test_landmarks_find_fitting_spots_away_from_the_camp() -> void:
	for map_seed in [11, 12, 13]:
		var parts := _new_landmark_map(map_seed)
		var terrain: TerrainMap = parts[0]
		var layout: StartingLayout = parts[1]
		var balance: FarmBalance = parts[2]
		_check_equal(layout.landmarks.size(), balance.landmarks.size(), "one of each")
		for hex in layout.landmarks:
			var landmark := layout.landmarks[hex]
			_check_equal(HexMath.distance(hex, layout.settlement_hex)
					>= StartingLayout.LANDMARK_MIN_DISTANCE, true, "%s far from camp" % landmark.id)
			if landmark.effect in [LandmarkDefinition.Effect.DEPOSIT,
					LandmarkDefinition.Effect.OLD_DELVE]:
				_check_equal([terrain.mountains.has(hex), layout.caves.get(hex)],
						[true, landmark.mineral], "%s is a cave of its mineral" % landmark.id)
				continue
			_check_equal(landmark.fits(terrain, hex), true, "%s fits its spot" % landmark.id)
			if not landmark.any_climate:
				_check_equal(terrain.get_climate(hex), landmark.climate, "%s climate" % landmark.id)
		var oasis := _find_landmark(layout, LandmarkDefinition.Effect.RICH_SOIL)
		for hex in HexMath.hexes_in_range(oasis, 2):
			if terrain.soil.has(hex):
				_check_equal(terrain.soil[hex], TerrainMap.Soil.RICH, "rich soil by the oasis")
		var saved := StartingLayout.from_save_data(
				JSON.to_native(JSON.from_native(layout.to_save_data())), balance)
		_check_equal(saved.landmarks, layout.landmarks, "saved with the map")


func test_landmarks_change_the_land_around_them() -> void:
	var parts := _new_landmark_map()
	var sim := FarmSim.new(parts[0], parts[1], parts[2])
	var found: Array[Vector2i] = []
	sim.landmark_found.connect(func(hex: Vector2i) -> void: found.append(hex))
	var spring := _find_landmark(parts[1], LandmarkDefinition.Effect.WARM_LAND)
	var grove := _find_landmark(parts[1], LandmarkDefinition.Effect.FAST_FORESTS)
	sim.reveal_around(spring, 3)
	sim.reveal_around(grove, 3)
	_check_equal(found.has(spring) and found.has(grove), true, "found when seen")
	var count := found.size()
	sim.reveal_around(spring, 3)
	_check_equal(found.size(), count, "only found once")
	var near := spring + Vector2i(2, 0)
	var far := spring + Vector2i(3, 0)
	_check_equal(parts[0].get_climate(near), TerrainMap.Climate.COLD, "cold land")
	_check_equal(sim.get_climate(near), TerrainMap.Climate.TEMPERATE, "mild within 2")
	_check_near(sim.get_field_grow_seconds(near), sim.get_grow_seconds(), "fields grow at full speed")
	_check_equal(sim.get_climate(far), parts[0].get_climate(far), "unchanged further out")
	_check_equal(sim._is_free(spring), false, "nothing built on a landmark")
	var near_forests := HexMath.hexes_in_range(grove, 2).filter(
			func(hex: Vector2i) -> bool: return hex != grove and sim.forests.has(hex))
	var forest: Vector2i = near_forests[0]
	_check_near(sim.get_forest_regrow_seconds(forest),
			sim.balance.forest_regrow_seconds / 4.0, "trees by the grove regrow 4 times faster")
	_check_equal(sim.is_protected_forest(forest), true, "and can't be cleared")
	_check_equal(sim._is_free(forest), false, "so nothing is placed there")


func test_old_roads_never_fade() -> void:
	var parts := _new_landmark_map()
	var layout: StartingLayout = parts[1]
	var sim := FarmSim.new(parts[0], layout, parts[2])
	var start := _find_landmark(layout, LandmarkDefinition.Effect.OLD_ROAD)
	_check_equal(layout.old_roads.size() >= 3, true, "a road of %d hexes" % layout.old_roads.size())
	var direction := layout.old_roads[0] - start
	for i in layout.old_roads.size():
		_check_equal(layout.old_roads[i], start + direction * (i + 1), "a straight line")
		_check_equal(parts[0].soil.has(layout.old_roads[i]), true, "on open land")
	for hex in layout.old_roads:
		_check_equal(sim.transport.roads.has(hex), true, "road from the start")
	sim.transport.clock += 1_000_000.0
	sim.transport.fade_unused_roads()
	for hex in layout.old_roads:
		_check_equal(sim.transport.roads.has(hex), true, "unused, still road")
	sim.transport.settle({}, 3600.0)
	for hex in layout.old_roads:
		_check_equal(sim.transport.roads.has(hex), true, "still road much later")


func test_ice_caves_and_orchards_help_what_stands_near() -> void:
	var parts := _new_landmark_map()
	var sim := FarmSim.new(parts[0], parts[1], parts[2])
	var ice := _find_landmark_named(parts[1], &"ice_cave")
	var food_cap := sim.get_storage(&"food")
	var wood_cap := sim.get_storage(&"wood")
	sim.storehouses[ice + Vector2i(5, 0)] = true
	var far_cap := sim.get_storage(&"food")
	sim.storehouses.clear()
	sim.storehouses[ice + Vector2i(1, 0)] = true
	var growth := sim.balance.storehouse_storage_growth
	_check_equal(far_cap, roundi(food_cap * growth), "a storehouse far away as usual")
	_check_equal(sim.get_storage(&"food"), roundi(food_cap * growth * growth), "twice as much")
	_check_equal(sim.get_storage(&"wood"), roundi(wood_cap * growth), "only for food")
	var orchard := _find_landmark_named(parts[1], &"wild_orchard")
	for hex in [orchard + Vector2i(1, 0), orchard + Vector2i(2, 0)]:
		if not parts[0].soil.has(hex):
			continue
		var plain: int = sim.balance.get_soil_food(parts[0].soil[hex])
		var bonus := 2 if HexMath.distance(hex, orchard) <= 1 else 0
		if sim.is_by_mountain(hex):
			continue
		_check_equal(sim.get_food_per_harvest(hex), plain + bonus, "orchard food at %s" % hex)


func test_frozen_lakes_and_great_oaks() -> void:
	var parts := _new_landmark_map()
	var layout: StartingLayout = parts[1]
	var sim := FarmSim.new(parts[0], layout, parts[2])
	var lake := _find_landmark_named(layout, &"frozen_lake")
	_check_equal(layout.ice.size() >= 3, true, "ice around the lake: %d" % layout.ice.size())
	for hex in layout.ice:
		sim.revealed[hex] = true
		_check_equal(HexMath.distance(hex, lake) <= 1, true, "ice next to the lake")
		_check_equal([sim.forests.has(hex), sim._is_free(hex), sim.transport.roads.has(hex)],
				[false, false, true], "no trees, nothing built, road for carriers at %s" % hex)
	var saved := StartingLayout.from_save_data(
			JSON.to_native(JSON.from_native(layout.to_save_data())), parts[2])
	_check_equal(saved.ice, layout.ice, "ice saved with the map")
	var oak := _find_landmark_named(layout, &"great_oak")
	var near := oak + Vector2i(2, 0)
	var far := oak + Vector2i(3, 0)
	_check_near(sim.get_upgrade_factor(near), 1.2, "workers near the oak 20% faster")
	_check_near(sim.get_upgrade_factor(far), 1.0, "not further out")


func test_old_delves_standing_stones_clay_banks_and_watchtowers() -> void:
	var parts := _new_landmark_map()
	var layout: StartingLayout = parts[1]
	var sim := FarmSim.new(parts[0], layout, parts[2])
	sim.food = 1_000_000
	sim.wood = 1_000_000
	var delve := _find_landmark_named(layout, &"old_delve")
	sim.reveal_around(delve, 1)
	sim.explored_caves[delve] = layout.caves[delve]
	for product: CraftBuildingDefinition in sim.get_mine_materials():
		sim.set_stock(product, 100)
	_check_equal(sim.build_mine(delve), true, "a mine on the delve")
	_check_equal(sim.mines[delve].level, 1, "starts as a deep mine")
	_check_equal(sim.mines[delve].second_mineral != null, true, "with a second mineral")

	var stones := _find_landmark_named(layout, &"standing_stones")
	var library := sim.balance.knowledge_source
	sim.craft_buildings[stones + Vector2i(1, 0)] = FarmSim.CraftBuilding.new(library)
	sim.craft_buildings[stones + Vector2i(0, 1)] = FarmSim.CraftBuilding.new(
			sim.balance.craft_buildings[0])
	sim.craft_buildings[stones + Vector2i(3, 0)] = FarmSim.CraftBuilding.new(library)
	_check_near(sim.get_upgrade_factor(stones + Vector2i(1, 0)), 1.5, "a library by the stones")
	_check_near(sim.get_upgrade_factor(stones + Vector2i(0, 1)), 1.0, "other crafts aren't")
	_check_near(sim.get_upgrade_factor(stones + Vector2i(3, 0)), 1.0, "nor libraries further out")

	var clay := _find_landmark_named(layout, &"clay_banks")
	var food := sim.food
	sim._pay(clay + Vector2i(1, 0), {&"food": 1000})
	_check_equal(food - sim.food, 700, "30% off next to the clay")
	food = sim.food
	sim._pay(clay + Vector2i(3, 0), {&"food": 1000})
	_check_equal(food - sim.food, 1000, "full price further out")

	var tower := _find_landmark_named(layout, &"watchtower_ruin")
	var knowledge := sim.get_knowledge()
	sim.reveal_around(tower, 1)
	_check_equal(sim.get_knowledge(), knowledge + 50, "finding it teaches")
	_check_equal(HexMath.hexes_in_range(tower, 6).all(func(hex: Vector2i) -> bool:
		return not parts[0].has_hex(hex) or sim.revealed.has(hex)), true, "shows 6 hexes around")
	sim.reveal_around(tower, 1)
	_check_equal(sim.get_knowledge(), knowledge + 50, "only once")


func test_clover_meadows_make_the_soil_better_over_time() -> void:
	var parts := _new_landmark_map()
	var terrain: TerrainMap = parts[0]
	var sim := FarmSim.new(terrain, parts[1], parts[2])
	var meadow := _find_landmark_named(parts[1], &"clover_meadow")
	var minutes: float = sim.landmarks[meadow].amount
	var before := {}
	for hex in HexMath.hexes_in_range(meadow, 2):
		if terrain.soil.has(hex):
			before[hex] = terrain.soil[hex]
	var poor_count := 0
	for hex: Vector2i in before:
		if hex != meadow:
			poor_count += TerrainMap.Soil.RICH - before[hex]
	sim.tick(minutes * 60.0 * 2.5)
	var steps := 0
	for hex: Vector2i in before:
		steps += terrain.soil[hex] - before[hex]
	_check_equal(steps, mini(2, poor_count), "two steps in two and a half rounds")
	_check_equal(terrain.soil[meadow], before[meadow], "the meadow itself stays")
	var saved := FarmSim.from_save_data(JSON.to_native(JSON.from_native(sim.to_save_data())),
			terrain, parts[1], parts[2])
	_check_equal(saved._soil_steps, sim._soil_steps, "saved")
	saved.transport.settle({}, minutes * 60.0 * 100.0)
	saved.tick(0.1)
	for hex: Vector2i in before:
		if hex != meadow:
			_check_equal(terrain.soil[hex], TerrainMap.Soil.RICH, "all rich in the end: %s" % hex)


func test_salting_needs_a_mine_on_the_salt_flats() -> void:
	var parts := _new_landmark_map()
	var sim := FarmSim.new(parts[0], parts[1], parts[2])
	var flats := _find_landmark_named(parts[1], &"salt_flats")
	var crater := _find_landmark_named(parts[1], &"meteor_crater")
	var salting := sim.balance.find_discovery(&"salting")
	sim._discoveries[sim.balance.find_discovery(&"carpentry")] = true
	sim._discoveries[sim.balance.find_discovery(&"land_management")] = true
	for ingredient: Variant in sim.get_discovery_cost(salting):
		sim.set_stock(ingredient, 1000)
	sim.mines[crater] = FarmSim.Mine.new(parts[1].caves[crater])
	_check_equal(sim.can_discover(salting), false, "a mine on another landmark doesn't count")
	sim.mines[flats] = FarmSim.Mine.new(parts[1].caves[flats])
	var food_need: float = sim.get_home_needs(0)[&"food"]
	_check_equal(sim.discover(salting), true, "made")
	_check_near(sim.get_home_needs(0)[&"food"], food_need * 0.75, "homes need a quarter less food")


func test_star_metal_needs_a_mine_on_the_crater() -> void:
	var parts := _new_landmark_map()
	var sim := FarmSim.new(parts[0], parts[1], parts[2])
	var crater := _find_landmark_named(parts[1], &"meteor_crater")
	var star_metal := sim.balance.find_discovery(&"star_metal")
	var star_iron: MineralDefinition = sim.balance.find_mineral(&"star_iron")
	sim._discoveries[sim.balance.find_discovery(&"smelting")] = true
	sim._discoveries[sim.balance.find_discovery(&"deep_mining")] = true
	for ingredient: Variant in sim.get_discovery_cost(star_metal):
		sim.set_stock(ingredient, 1000)
	_check_equal(sim.can_discover(star_metal), false, "no mine on the crater yet")
	var other := Vector2i(-999, -999)
	for cave in parts[1].caves:
		if cave != crater:
			other = cave
	sim.explored_caves[other] = parts[1].caves[other]
	sim.mines[other] = FarmSim.Mine.new(parts[1].caves[other])
	_check_equal(sim.can_discover(star_metal), false, "an ordinary mine doesn't count")
	sim.explored_caves[crater] = star_iron
	sim.mines[crater] = FarmSim.Mine.new(star_iron)
	var speed := sim.get_upgrade_factor(crater)
	_check_equal(sim.discover(star_metal), true, "made")
	_check_equal(sim.get_stock(star_iron), 1000 - star_metal.mineral_costs[star_iron],
			"paid with star iron")
	_check_near(sim.get_upgrade_factor(crater), speed * 1.25, "every worker 25% faster")


func _new_traveller(kind: TravellerDefinition.Kind, price_factor := 1.0,
		amount_share := 0.2) -> TravellerDefinition:
	var traveller := TravellerDefinition.new()
	traveller.kind = kind
	traveller.price_factor = price_factor
	traveller.amount_share = amount_share
	return traveller


func test_travellers_come_after_the_opening_and_leave_again() -> void:
	var sim := _new_farm_with_fields(6)
	sim.balance.travellers = [_new_traveller(TravellerDefinition.Kind.WORKER)]
	sim.balance.traveller_stay_minutes = 2.0
	sim.balance.traveller_min_minutes = 3.0
	sim.balance.traveller_max_minutes = 6.0
	sim.visits.seconds_to_next = 60.0
	var came := []
	sim.traveller_changed.connect(func() -> void: came.append(sim.visits.current != null))
	_advance(sim, 120.0)
	_check_equal(sim.visits.current, null, "nobody before the first lumber camp")
	sim.lumber_camps[Vector2i(-5, 5)] = FarmSim.GatheringPlace.new()
	_advance(sim, 61.0)
	_check_equal(sim.visits.current != null, true, "a wanderer came")
	_advance(sim, 121.0)
	_check_equal(sim.visits.current, null, "and left after two minutes")
	_check_equal(came, [true, false], "the view heard both")
	_check_equal(sim.visits.seconds_to_next >= 3.0 * 60.0 - 2.0
			and sim.visits.seconds_to_next <= 6.0 * 60.0, true, "the next one in 3 to 6 minutes")


func test_a_wanderer_joins_for_half_a_workers_price() -> void:
	var sim := _new_farm_with_fields(6)
	var visits := sim.visits
	var wanderer := _new_traveller(TravellerDefinition.Kind.WORKER, 0.5)
	visits.current = visits.make_offer(sim, wanderer)
	var factor := visits.get_price_factor(wanderer, visits.current.person)
	_check_equal(visits.current.wants, {&"food": ceili(sim.get_worker_cost() * factor)},
			"about half price")
	_check_equal(factor >= 0.45 and factor <= 0.55, true, "within 10%% of half: %f" % factor)
	sim.food = 0
	_check_equal(sim.accept_traveller(), false, "not without the food")
	sim.food = 100_000
	var workers := sim.worker_count
	var food := sim.food
	var price: int = visits.current.wants[&"food"]
	_check_equal(sim.accept_traveller(), true, "hired")
	_check_equal([sim.worker_count, sim.food, visits.current], [workers + 1, food - price, null],
			"one more worker, food paid, gone")
	sim.worker_count = sim.get_housing()
	_check_equal(visits.make_offer(sim, wanderer), null, "no wanderer without room")


func test_peddlers_and_merchants_deal_in_known_goods() -> void:
	var sim := _new_farm_with_fields(6)
	var visits := sim.visits
	var iron := _new_mineral_named("iron")
	sim.balance.minerals = [iron, _new_mineral_named("gold")]
	_check_equal(visits.make_offer(sim, _new_traveller(TravellerDefinition.Kind.SELLER)), null,
			"nothing to sell before any mineral is known")
	sim.explored_caves[CAVE] = iron
	var seller := _new_traveller(TravellerDefinition.Kind.SELLER, 2.0)
	var peddler := visits.make_offer(sim, seller)
	var amount: int = peddler.gives[iron]
	_check_equal(peddler.gives.keys(), [iron], "sells the known mineral only")
	_check_equal(peddler.wants, {&"food": ceili(amount * sim.balance.mineral_trade_value
			* visits.get_price_factor(seller, peddler.person))}, "at about twice its worth")
	sim.food = sim.get_storage(&"food")
	sim.wood = 0
	var merchant := visits.make_offer(sim, _new_traveller(TravellerDefinition.Kind.TRADER, 0.8, 0.25))
	var food_taken: int = merchant.wants[&"food"]
	_check_equal(merchant.wants.keys(), [&"food"], "takes what the camp has most of")
	_check_equal(merchant.gives.keys().size(), 1, "gives one thing")
	var given: Variant = merchant.gives.keys()[0]
	_check_equal(given is StringName and given == &"food", false, "something else")
	_check_equal(merchant.gives[given] * visits.get_value(sim, given) <= food_taken * 0.8 + 0.001,
			true, "worth at most 80% of what it takes")
	sim.food = 0
	_check_equal(visits.make_offer(sim, _new_traveller(TravellerDefinition.Kind.TRADER)), null,
			"no trade when nothing is plentiful")


func test_a_cartographer_shows_the_nearest_hidden_find() -> void:
	var parts := _new_landmark_map()
	var sim := FarmSim.new(parts[0], parts[1], parts[2])
	var visits := sim.visits
	var hidden: Array = (sim.ruins.keys() + sim.landmarks.keys()).filter(
			func(hex: Vector2i) -> bool: return not sim.revealed.has(hex))
	hidden.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return HexMath.distance(a, sim.settlement_hex) < HexMath.distance(b, sim.settlement_hex))
	var guide := _new_traveller(TravellerDefinition.Kind.GUIDE, 1.0, 0.15)
	visits.current = visits.make_offer(sim, guide)
	var factor := visits.get_price_factor(guide, visits.current.person)
	var shown := visits.current.reveal_hex
	_check_equal([hidden.has(shown), HexMath.distance(shown, sim.settlement_hex)],
			[true, HexMath.distance(hidden[0], sim.settlement_hex)],
			"a hidden ruin or landmark nearest the camp")
	_check_equal(visits.current.wants, {&"food": ceili(sim.get_storage(&"food") * 0.15 * factor),
			&"wood": ceili(sim.get_storage(&"wood") * 0.15 * factor)}, "asks for food and wood")
	sim.food = sim.get_storage(&"food")
	sim.wood = sim.get_storage(&"wood")
	_check_equal(sim.accept_traveller(), true, "paid")
	_check_equal(sim.revealed.has(shown), true, "now in sight")
	sim.visits.current = visits.make_offer(sim, _new_traveller(TravellerDefinition.Kind.GUIDE))
	OfflineProgress.apply(sim, 600.0)
	_check_equal(sim.visits.current, null, "travellers don't wait while the game is closed")


func test_travellers_remember_how_they_were_treated() -> void:
	var sim := _new_farm_with_fields(6)
	var visits := sim.visits
	var wanderer := _new_traveller(TravellerDefinition.Kind.WORKER, 0.5)
	wanderer.id = &"wanderer"
	wanderer.names = PackedStringArray(["Bram"])
	sim.balance.travellers = [wanderer]
	sim.food = 1_000_000
	var first := visits.get_price_factor(wanderer, "Bram")
	visits.current = visits.make_offer(sim, wanderer, "Bram")
	_check_equal(sim.accept_traveller(), true, "hired Bram")
	var memory := visits.get_memory(wanderer, "Bram")
	_check_equal([memory.visits, memory.goodwill], [1, 1], "Bram remembers one good visit")
	_check_near(visits.get_price_factor(wanderer, "Bram"), first * 0.94, "prices 6% better")
	for i in 5:
		visits.current = visits.make_offer(sim, wanderer, "Bram")
		sim.send_traveller_away()
	_check_equal(visits.get_memory(wanderer, "Bram").goodwill, TravellerVisits.UNWELCOME_GOODWILL,
			"sent away too often")
	_check_equal(visits.make_visit(sim), null, "Bram doesn't come any more")
	var copy := TravellerVisits.new(sim.balance)
	copy.load_save_data(JSON.to_native(JSON.from_native(visits.to_save_data())))
	_check_equal(copy.get_memory(wanderer, "Bram").visits, 6, "visits saved")
	_check_equal(copy.get_memory(wanderer, "Bram").goodwill, TravellerVisits.UNWELCOME_GOODWILL,
			"goodwill saved")


func test_traveller_memories_survive_saving_the_game() -> void:
	var parts := _new_landmark_map()
	var sim := FarmSim.new(parts[0], parts[1], parts[2])
	var peddler: TravellerDefinition = sim.balance.travellers.filter(func(kind: TravellerDefinition) -> bool:
		return kind.kind == TravellerDefinition.Kind.SELLER)[0]
	var memory := TravellerVisits.Memory.new()
	memory.visits = 3
	memory.goodwill = 2
	sim.visits.memories[TravellerVisits.get_key(peddler, peddler.names[0])] = memory
	var loaded := FarmSim.from_save_data(JSON.to_native(JSON.from_native(sim.to_save_data())),
			parts[0], parts[1], parts[2])
	var kept := loaded.visits.get_memory(peddler, peddler.names[0])
	_check_equal([kept.visits, kept.goodwill], [3, 2], "the peddler still remembers")


func test_scholars_collectors_pilgrims_and_prospectors() -> void:
	var parts := _new_landmark_map()
	var sim := FarmSim.new(parts[0], parts[1], parts[2])
	var visits := sim.visits
	sim.food = sim.get_storage(&"food")
	sim.wood = sim.get_storage(&"wood")
	var knowledge := sim.balance.knowledge_source
	var scholar := _new_traveller(TravellerDefinition.Kind.TEACHER, 1.5, 0.15)
	visits.current = visits.make_offer(sim, scholar)
	var taught: int = visits.current.gives[knowledge]
	_check_equal(taught, floori(sim.get_storage(knowledge) * 0.15), "teaches 15% of the cap")
	_check_equal(sim.accept_traveller(), true, "paid the scholar")
	_check_equal(sim.get_knowledge(), taught, "knowledge learned")

	var iron: MineralDefinition = sim.balance.find_mineral(&"iron_ore")
	sim.explored_caves[parts[1].caves.keys()[0]] = iron
	sim.set_stock(iron, sim.get_storage(iron))
	sim.food = 0
	var collector := _new_traveller(TravellerDefinition.Kind.BUYER, 1.2, 0.25)
	visits.current = visits.make_offer(sim, collector)
	_check_equal(visits.current.wants.keys()[0] is MineralDefinition
			or visits.current.wants.keys()[0] is CraftBuildingDefinition, true, "buys goods")
	_check_equal(visits.current.gives.keys(), [&"food"], "pays in food")
	_check_equal(sim.accept_traveller(), true, "sold")
	_check_equal(sim.food > 0, true, "food in hand")

	var pilgrim := _new_traveller(TravellerDefinition.Kind.BLESSING, 1.0, 0.05)
	pilgrim.amount = 0.1
	pilgrim.duration_minutes = 5.0
	sim.food = sim.get_storage(&"food")
	var hex: Vector2i = parts[1].caves.keys()[0]
	var speed := sim.get_upgrade_factor(hex)
	visits.current = visits.make_offer(sim, pilgrim)
	_check_equal(sim.accept_traveller(), true, "blessed")
	_check_near(sim.get_upgrade_factor(hex), speed * 1.1, "10% faster")
	_check_equal(visits.make_offer(sim, pilgrim), null, "no second blessing while one lasts")
	sim.tick(301.0)
	_check_near(sim.get_upgrade_factor(hex), speed, "over after 5 minutes")

	var prospector := _new_traveller(TravellerDefinition.Kind.PROSPECTOR, 1.0, 0.1)
	var tools := sim.balance.find_craft_building(&"workshop")
	sim.set_stock(tools, sim.get_storage(tools))
	sim.food = sim.get_storage(&"food")
	visits.current = visits.make_offer(sim, prospector)
	var cave := visits.current.cave_hex
	_check_equal(visits.current.wants.has(tools), true, "asks for tools")
	_check_equal(sim.explored_caves.has(cave), false, "an unexplored cave")
	var learned := sim.get_knowledge()
	_check_equal(sim.accept_traveller(), true, "paid the prospector")
	_check_equal([sim.explored_caves.has(cave), sim.revealed.has(cave)], [true, true], "explored")
	_check_equal(sim.get_knowledge(), learned + sim.balance.cave_knowledge, "and it teaches")


func test_the_discovery_grid_fits_together() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var spots := {}
	for discovery in balance.discoveries:
		_check_equal(spots.has(discovery.grid_hex) or discovery.grid_hex == FarmSim.DISCOVERY_ORIGIN,
				false, "%s has a spot of its own" % discovery.id)
		spots[discovery.grid_hex] = true
		if discovery.prerequisites.is_empty():
			_check_equal(HexMath.distance(discovery.grid_hex, FarmSim.DISCOVERY_ORIGIN), 1,
					"%s needs nothing, so it touches the camp" % discovery.id)
		for earlier in discovery.prerequisites:
			_check_equal(HexMath.distance(earlier.grid_hex, discovery.grid_hex), 1,
					"%s sits next to %s" % [discovery.id, earlier.id])


func test_every_discovery_can_be_reached() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	_check_equal(balance.knowledge_source != null and balance.knowledge_source.discovery == null,
			true, "knowledge needs no discovery")
	var made: Array[DiscoveryDefinition] = []
	var buildable := func(product: CraftBuildingDefinition) -> bool:
		return product.discovery == null or made.has(product.discovery)
	var has_changed := true
	while has_changed:
		has_changed = false
		for discovery in balance.discoveries:
			if made.has(discovery) or not discovery.prerequisites.all(made.has):
				continue
			if discovery.product_costs.keys().all(buildable):
				made.append(discovery)
				has_changed = true
	_check_equal(made.size(), balance.discoveries.size(), "all of them, in some order")
	var ids := balance.discoveries.map(func(discovery: DiscoveryDefinition) -> StringName:
		return discovery.id)
	for discovery in balance.discoveries:
		_check_equal(ids.count(discovery.id), 1, "unique id %s" % discovery.id)
		_check_equal(discovery.display_name.is_empty() or discovery.description.is_empty(), false,
				"texts")


## A farm with slow carriers that knows supply routes.
func _new_routing_farm() -> FarmSim:
	var sim := _new_carried_farm(10)
	sim.balance.routing = _new_discovery(0)
	sim._discoveries[sim.balance.routing] = true
	return sim


## Builds a craft building out of town, on the free site nearest the farmstead.
func _add_remote_craft_building(sim: FarmSim, craft: CraftBuildingDefinition) -> Vector2i:
	if sim.huts.is_empty():
		_build_hut(sim)
	var sites := sim.get_craft_building_sites().filter(
			func(hex: Vector2i) -> bool: return not sim.can_place_in_village(hex))
	sites.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return HexMath.distance(a, Vector2i.ZERO) < HexMath.distance(b, Vector2i.ZERO))
	sim.food += sim.get_craft_building_cost(craft)
	sim.wood += sim.get_craft_building_wood_cost(craft)
	_check_equal(sim.buy_craft_building_at(sites[0], craft), true, "built out of town")
	return sites[0]


func _ripen(sim: FarmSim) -> void:
	for field in sim.farmland:
		sim.farmland[field] = 1.0


func test_supply_routes_are_off_until_discovered_and_chosen() -> void:
	var sim := _new_carried_farm(10)
	var craft := _new_craft()
	var craft_hex := _add_craft_building(sim, craft)
	_check_equal(sim.set_sends_to_production(Vector2i.ZERO, true), false, "not discovered")
	var far := Vector2i(3, -1)
	_check_equal(sim.can_place_craft_building(far), false, "only in the village yet")
	sim.balance.routing = _new_discovery(0)
	sim._discoveries[sim.balance.routing] = true
	_check_equal(sim.can_place_craft_building(far), true, "anywhere once discovered")
	_check_equal(sim.get_route_target(Vector2i.ZERO), FarmSim.NO_TARGET, "to the camp at first")
	_check_equal(sim.set_sends_to_production(Vector2i.ZERO, true), true, "switched")
	_check_equal(sim.get_route_target(Vector2i.ZERO), craft_hex, "to the user of food")
	_check_equal(sim.get_suppliers(craft_hex), [Vector2i.ZERO], "listed at the craft building")


func test_routed_goods_fill_the_craft_building_and_the_rest_goes_to_the_camp() -> void:
	var sim := _new_routing_farm()
	var craft_hex := _add_craft_building(sim, _new_craft())
	sim.set_sends_to_production(Vector2i.ZERO, true)
	_ripen(sim)
	sim.food = 0
	_advance(sim, 30.0)
	var store: Dictionary = sim.craft_buildings[craft_hex].store
	_check_equal(store.get(&"food", 0) > 0, true, "the craft building got food")
	_check_equal(sim.food, 0, "and the camp none yet")
	_advance(sim, 400.0)
	_check_equal(store.get(&"food", 0), sim.get_store_capacity(), "until it was full")
	_check_equal(sim.food > 0, true, "then the camp got the rest")
	_check_equal(sim.get_output_per_minute(Vector2i.ZERO) > 0.0, true, "the farmstead kept on")


func test_village_craft_buildings_use_what_was_routed_to_them() -> void:
	var sim := _new_routing_farm()
	var craft := _new_craft()
	var hex := _add_craft_building(sim, craft)
	sim.unassign_worker(Vector2i.ZERO)
	_staff(sim, hex)
	sim.craft_buildings[hex].store[&"food"] = 10
	sim.food = 0
	_advance(sim, craft.seconds_per_product * 3.0)
	_check_equal(sim.get_product_count(craft), 2, "made from its own store")
	_check_equal(sim.craft_buildings[hex].store.is_empty(), true, "used up")


func test_routes_go_to_the_nearest_building_that_uses_the_goods() -> void:
	var sim := _new_routing_farm()
	var iron := _new_mineral_named("iron")
	var smelter := _new_craft()
	smelter.food_per_product = 0
	smelter.minerals_per_product = {iron: 1}
	sim.explored_caves[CAVE] = iron
	_add_remote_craft_building(sim, smelter)
	sim.set_sends_to_production(Vector2i.ZERO, true)
	_check_equal(sim.get_route_target(Vector2i.ZERO), FarmSim.NO_TARGET, "smelters take no food")
	var village := _add_craft_building(sim, _new_craft())
	_check_equal(sim.get_route_target(Vector2i.ZERO), village, "the village one is the only user")
	var close := _add_remote_craft_building(sim, _new_craft())
	_check_equal(sim.get_route_target(Vector2i.ZERO), close, "now the nearer one")
	_check_equal(sim.is_town(close), false, "out of town")


func test_craft_buildings_out_of_town_fetch_and_deliver_by_carrier() -> void:
	var sim := _new_routing_farm()
	var craft := _new_craft()
	var hex := _add_remote_craft_building(sim, craft)
	_staff(sim, hex)
	sim.food = 1000
	sim.find_ways()
	_advance(sim, 5.0)
	_check_equal(sim.get_product_count(craft), 0, "nothing at the camp before the carrier")
	_advance(sim, 600.0)
	var building := sim.craft_buildings[hex]
	_check_equal(sim.get_product_count(craft) > 10, true,
			"products reached the camp: %d" % sim.get_product_count(craft))
	_check_equal(building.store.get(&"food", 0) <= sim.get_store_capacity(), true, "store kept")
	# Workers only use what was brought.
	building.store.clear()
	sim.get_workplace(hex).carrier.load.erase(&"food")
	# And no food reaches the camp for the carrier to fetch.
	sim.unassign_worker(Vector2i.ZERO)
	sim.get_workplace(Vector2i.ZERO).store.clear()
	sim.get_workplace(Vector2i.ZERO).carrier.load.clear()
	sim.food = 0
	var before := sim.get_product_count(craft) + sim.get_stored(hex) + _carried(sim, hex, craft)
	building.progress = 0.0
	_advance(sim, 30.0)
	_check_equal(sim.get_product_count(craft) + sim.get_stored(hex) + _carried(sim, hex, craft),
			before, "nothing made without supplies")


func _carried(sim: FarmSim, hex: Vector2i, craft: CraftBuildingDefinition) -> int:
	return sim.get_workplace(hex).carrier.load.get(craft, 0)


func test_goods_the_craft_building_never_uses_still_reach_the_camp() -> void:
	var sim := _new_routing_farm()
	_add_craft_building(sim, _new_craft())
	sim.set_sends_to_production(Vector2i.ZERO, true)
	sim.unassign_worker(Vector2i.ZERO)
	var place := sim.get_workplace(Vector2i.ZERO)
	place.store = {&"food": 5, &"wood": 4}
	sim.tick(TICK)
	_check_equal([place.carrier.to_target, place.carrier.load], [true, {&"food": 5}],
			"food to the craft building, the wood waits")
	_advance(sim, 60.0)
	place.store = {&"food": 5, &"wood": 10}
	sim.tick(TICK)
	_check_equal([place.carrier.to_target, place.carrier.load], [false, {&"wood": 10}],
			"a full load of wood goes to the camp")


func test_time_away_treats_supply_routes_as_going_through_the_camp() -> void:
	var sim := _new_routing_farm()
	var craft := _new_craft()
	var hex := _add_remote_craft_building(sim, craft)
	_staff(sim, hex)
	sim.set_sends_to_production(Vector2i.ZERO, true)
	_ripen(sim)
	sim.food = 500
	_advance(sim, 60.0)
	var products := sim.get_product_count(craft) + sim.get_stored(hex)
	OfflineProgress.apply(sim, 3600.0)
	_check_equal(sim.craft_buildings[hex].store.is_empty(), true, "stores emptied into the camp")
	_check_equal(sim.get_product_count(craft) > products + 100, true,
			"kept crafting: %d" % sim.get_product_count(craft))
	_advance(sim, 120.0)
	_check_equal(sim.get_route_target(Vector2i.ZERO), hex, "and routes go on afterwards")
	_check_equal(sim.craft_buildings[hex].store.get(&"food", 0) > 0, true, "supplied again")


func test_one_press_routes_every_supplier_in_reach() -> void:
	var sim := _new_routing_farm()
	var craft_hex := _add_remote_craft_building(sim, _new_craft())
	_check_equal(sim.get_routable_suppliers(craft_hex), [Vector2i.ZERO], "the farmstead in reach")
	_check_equal(sim.route_suppliers_to(craft_hex), 1, "switched")
	_check_equal(sim.sends_to_production(Vector2i.ZERO), true, "sends now")
	_check_equal(sim.sends_to_production(Vector2i(-5, 5)), false, "far lumber camp left alone")
	_check_equal(sim.get_routable_suppliers(craft_hex), [], "nothing left to switch")


func test_goods_on_their_way_to_a_demolished_building_go_to_the_camp() -> void:
	var sim := _new_routing_farm()
	var craft_hex := _add_remote_craft_building(sim, _new_craft())
	sim.set_sends_to_production(Vector2i.ZERO, true)
	_ripen(sim)
	sim.food = 0
	var carrier := sim.get_workplace(Vector2i.ZERO).carrier
	for i in 6000:
		sim.tick(TICK)
		if carrier.to_target and carrier.phase == FarmSim.Carrier.Phase.GOING:
			break
	_check_equal(carrier.to_target, true, "on its way")
	_check_equal(sim.demolish(craft_hex), true, "taken down")
	_advance(sim, 60.0)
	_check_equal(sim.food > 0, true, "the camp got it")
	_check_equal(carrier.seconds_left < 1000.0, true, "the carrier isn't stuck")


func test_supply_routes_survive_saving() -> void:
	var sim := _new_routing_farm()
	var craft := _new_craft()
	var craft_hex := _add_remote_craft_building(sim, craft)
	var village := _add_craft_building(sim, craft)
	sim.set_sends_to_production(Vector2i.ZERO, true)
	_ripen(sim)
	_advance(sim, 45.0)
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	sim.balance.craft_buildings = [craft]
	craft.id = &"test_craft"
	sim.balance.discoveries = [sim.balance.routing]
	var loaded := FarmSim.from_save_data(JSON.to_native(JSON.from_native(sim.to_save_data())),
			sim._terrain, layout, sim.balance)
	_check_equal(loaded.craft_buildings[craft_hex].is_remote, true, "still out of town")
	_check_equal(loaded.craft_buildings[village].is_remote, false, "still in the village")
	_check_equal(loaded.sends_to_production(Vector2i.ZERO), true, "still routed")
	_check_equal(loaded.get_route_target(Vector2i.ZERO), sim.get_route_target(Vector2i.ZERO),
			"same target")
	_check_equal(loaded.get_goods_on_the_way(), sim.get_goods_on_the_way(), "goods on the way")
	for hex: Vector2i in [craft_hex, village]:
		_check_equal(loaded.craft_buildings[hex].store, sim.craft_buildings[hex].store,
				"store at %s" % hex)


func test_each_better_home_makes_the_next_one_pricier() -> void:
	var smelter := _new_craft()
	var house := _new_home(7, {smelter: 10})
	var sim := _new_farm()
	sim.balance.homes = [house]
	for i in 2:
		_build_hut(sim)
	_add_craft_building(sim, smelter)
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim._products[smelter] = 1000
	sim.improve(sim.huts.keys()[0])
	_check_equal(sim.get_tier_food_cost(house) > house.food_cost, true, "food")
	_check_equal(sim.get_tier_wood_cost(house) > house.wood_cost, true, "wood")
	_check_equal(sim.get_tier_product_cost(house, smelter) > 10, true, "bars")


func test_huts_from_older_saves_stay_huts() -> void:
	var sim := _new_farm()
	_build_hut(sim)
	var data := sim.to_save_data()
	data.huts = data.huts.keys()
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	var loaded := FarmSim.from_save_data(data, _new_flat_terrain(), layout, sim.balance)
	_check_equal(loaded.huts, sim.huts, "same plain hut")


func test_clicks_craft_without_workers_but_not_without_ingredients() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	var hex := _add_craft_building(sim, craft)
	sim.food = craft.food_per_product - 1
	_check_equal(sim.work(hex), false, "too little food")
	sim.food = craft.food_per_product
	for i in craft.clicks_per_product - 1:
		_check_equal(sim.work(hex), true, "click counts")
	_check_equal(sim.get_product_count(craft), 0, "one click short")
	_check_equal(sim.food, craft.food_per_product, "nothing used up yet")
	sim.work(hex)
	_check_equal([sim.get_product_count(craft), sim.food], [1, 0], "done by the last click")


func test_clicks_and_workers_share_the_same_progress() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	var hex := _add_craft_building(sim, craft)
	_staff(sim, hex)
	sim.food = 1000
	_advance(sim, craft.seconds_per_product * 0.5)
	for i in ceili(craft.clicks_per_product * 0.5):
		sim.work(hex)
	_check_equal(sim.get_product_count(craft), 1, "half by the worker, half by clicks")


func test_craft_workers_are_spread_over_buildings_of_a_kind() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	_check_equal(sim.assign_craft_worker(craft), false, "no building yet")
	var first := _add_craft_building(sim, craft)
	var second := _add_craft_building(sim, craft)
	for i in 2:
		_hire(sim)
		_check_equal(sim.assign_craft_worker(craft), true, "assigned")
	_check_equal([sim.craft_buildings[first].worker_count,
			sim.craft_buildings[second].worker_count], [1, 1], "one each")
	_check_equal(sim.idle_worker_count, 0, "nobody idle")
	for i in 2:
		_check_equal(sim.unassign_craft_worker(craft), true, "removed")
	_check_equal(sim.unassign_craft_worker(craft), false, "nobody left")
	_check_equal(sim.idle_worker_count, 2, "all idle again")


func test_caves_are_explored_then_mined() -> void:
	var iron := MineralDefinition.new()
	var tools := _new_craft()
	var sim := _new_farm()
	sim.balance.mining_equipment = tools
	sim._caves = {CAVE: iron}
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim._products[tools] = 1_000_000
	_check_equal(sim.build_mine(CAVE), false, "rich, but not explored yet")
	sim.food = sim.get_cave_cost()
	sim._products[tools] = sim.get_cave_materials()[tools] - 1
	_check_equal(sim.explore_cave(CAVE), false, "too few tools")
	_check_equal(sim.is_mineral_discovered(iron), false, "contents unknown")
	sim._products[tools] += 1
	_check_equal(sim.explore_cave(CAVE), true, "explored")
	_check_equal([sim.food, sim.get_product_count(tools)], [0, 0], "costs paid")
	_check_equal(sim.is_mineral_discovered(iron), true, "contents known")
	_check_equal(sim.explore_cave(CAVE), false, "only once")

	sim.food = sim.get_mine_cost()
	sim.wood = sim.get_mine_wood_cost()
	sim._products[tools] = sim.get_mine_materials()[tools]
	_check_equal(sim.build_mine(CAVE), true, "mine built")
	_check_equal([sim.food, sim.wood, sim.get_product_count(tools)], [0, 0, 0], "costs paid")
	_check_equal(sim.build_mine(CAVE), false, "only once")
	_advance(sim, 60.0)
	_check_equal(sim.get_mineral_count(iron), 0, "needs a worker")
	_staff(sim, CAVE)
	_advance(sim, iron.seconds_per_piece * 5.0 + 0.1)
	_check_equal(sim.get_mineral_count(iron), 5, "five pieces")


func test_refining_needs_discovered_minerals_and_uses_them() -> void:
	var iron := MineralDefinition.new()
	var coal := MineralDefinition.new()
	var smelter := _new_craft()
	smelter.food_per_product = 0
	smelter.minerals_per_product = {iron: 2, coal: 1}
	var sim := _new_farm()
	_build_hut(sim)
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim.explored_caves[CAVE] = iron
	_check_equal(sim.can_afford_craft_building(smelter), false, "coal not found yet")
	sim.explored_caves[CAVE + Vector2i(0, 1)] = coal
	var hex := _add_craft_building(sim, smelter)
	_staff(sim, hex)
	sim._minerals = {iron: 5, coal: 9}
	_advance(sim, smelter.seconds_per_product * 6.0)
	_check_equal(sim.get_product_count(smelter), 2, "iron runs out first")
	_check_equal([sim.get_mineral_count(iron), sim.get_mineral_count(coal)], [1, 7], "used up")


func test_nothing_can_be_built_on_mountains() -> void:
	var terrain := _new_flat_terrain([Vector2i(-3, 0)])
	var mountain := Vector2i(2, 0)
	terrain.soil.erase(mountain)
	terrain.mountains[mountain] = true
	var sim := _new_farm(terrain)
	sim.are_lumber_camps_unlocked = true
	sim.food = 1_000_000
	sim.wood = 1_000_000
	_check_equal(sim.buy_farmland_at(mountain), false, "farmland")
	_check_equal(sim.buy_farmstead_at(mountain), false, "farmstead")
	_check_equal(sim.buy_lumber_camp_at(mountain), false, "lumber camp")
	_check_equal(sim.can_place_in_village(mountain), false, "village")


func test_nearest_hexes_gives_any_number_without_holes() -> void:
	for count: int in [1, 7, 91, 256, 500]:
		var hexes := HexMath.nearest_hexes(Vector2i(3, -2), count)
		_check_equal(hexes.size(), count, "asked for %d" % count)
		var chosen: Dictionary[Vector2i, bool] = {}
		for hex in hexes:
			chosen[hex] = true
		_check_equal(chosen.size(), count, "no duplicates")
		# Everything left out must be at least as far away as everything chosen.
		var origin := HexMath.to_pixel(Vector2i(3, -2), 1.0)
		var farthest := 0.0
		for hex in hexes:
			farthest = maxf(farthest, HexMath.to_pixel(hex, 1.0).distance_to(origin))
		for hex in HexMath.hexes_in_range(Vector2i(3, -2), 20):
			if not chosen.has(hex):
				_check_equal(HexMath.to_pixel(hex, 1.0).distance_to(origin) >= farthest - 0.001,
						true, "nearest first")


func test_nothing_happens_outside_of_sight() -> void:
	var hidden_tree := Vector2i(4, 1)
	var sim := _new_hidden_sim([hidden_tree])
	var far := Vector2i(3, 2)
	_check_equal(sim.revealed.has(far), false, "hidden")
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim.are_lumber_camps_unlocked = true
	_check_equal(sim.buy_farmstead_at(Vector2i.ZERO), true, "farmstead in sight")
	_hire(sim)
	var hidden_ruins := Vector2i(-5, 5)
	var hidden_cave := Vector2i(-5, 4)
	sim.ruins[hidden_ruins] = true
	sim._caves = {hidden_cave: MineralDefinition.new()}
	sim.food = 1_000_000
	_check_equal(sim.buy_lumber_camp_at(Vector2i(5, 0)), false, "hidden land")
	_check_equal(sim.explore_ruins(hidden_ruins), false, "hidden ruins")
	_check_equal(sim.get_unexplored_caves().is_empty(), true, "hidden cave not listed")
	_check_equal(sim.explore_cave(hidden_cave), false, "hidden cave")


func test_everything_built_extends_the_view() -> void:
	var sim := _new_hidden_sim([])
	var balance := sim.balance
	var check_sight := func(center: Vector2i, sight: int, what: String) -> void:
		for hex in HexMath.hexes_in_range(center, sight):
			if sim._terrain.has_hex(hex):
				_check_equal(sim.revealed.has(hex), true, "%s sees %s" % [what, hex])
	check_sight.call(sim.settlement_hex, balance.settlement_sight, "camp")
	sim.food = sim.get_farmstead_cost()
	sim.buy_farmstead_at(Vector2i.ZERO)
	check_sight.call(Vector2i.ZERO, balance.outpost_sight, "farmstead")
	sim.food = sim.get_farmland_cost()
	sim.buy_farmland_at(Vector2i(2, 0))
	check_sight.call(Vector2i(2, 0), balance.farmland_sight, "farmland")
	_hire(sim)
	sim.ruins[Vector2i(-2, 0)] = true
	_check_equal(sim.explore_ruins(Vector2i(-2, 0)), true, "explored")
	check_sight.call(Vector2i(-2, 0), balance.ruins_sight, "ruins")


func test_later_ruins_give_more() -> void:
	var sim := _new_farm()
	_hire(sim)
	var second := Vector2i(-3, 3)
	sim.ruins[second] = true
	sim.food = 0
	sim.explore_ruins(RUINS)
	var first_reward := sim.food
	sim.food = 0
	sim.explore_ruins(second)
	_check_equal(sim.food, roundi(first_reward * sim.balance.ruins_reward_growth), "second ruins")


func test_saves_from_before_hidden_land_still_load() -> void:
	var sim := _new_farm()
	_hire(sim)
	sim.explore_ruins(RUINS)
	var data := sim.to_save_data()
	data.erase("revealed")
	data.erase("ruins_explored_count")
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	layout.ruins[RUINS] = true
	var loaded := FarmSim.from_save_data(data, _new_flat_terrain(), layout, sim.balance)
	_check_equal(loaded.ruins_explored_count, 1, "ruins counted")
	_check_equal(loaded.revealed.has(Vector2i(-3, 0)), true, "sees around its farmstead")


func test_settlement_survives_saving_and_loading() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), 4)
	var layout := StartingLayout.generate(terrain, 4, balance.minerals)
	var sim := _new_busy_settlement(terrain, layout, balance)
	var path := "user://test_save.json"
	_check_equal(SaveFile.write(path, {"terrain": terrain.to_save_data(),
			"layout": layout.to_save_data(), "sim": sim.to_save_data()}), true, "written")
	var data := SaveFile.read(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var loaded_terrain := TerrainMap.from_save_data(data.terrain)
	var loaded_layout := StartingLayout.from_save_data(data.layout, balance)
	var loaded := FarmSim.from_save_data(data.sim, loaded_terrain, loaded_layout, balance)
	_check_equal(loaded_terrain.to_save_data(), terrain.to_save_data(), "same land")
	_check_equal(loaded_layout.to_save_data(), layout.to_save_data(), "same layout")
	var difference := _find_difference(loaded.to_save_data(), sim.to_save_data())
	_check_equal(difference, "", "same settlement")
	# Both have to play on alike, which catches state nobody saved. Saved floats
	# lose their last digit, so a field or tree that ripens exactly on a tick can
	# do so one tick later: stocks may differ by a single harvest.
	for each: FarmSim in [sim, loaded]:
		_advance(each, 90.0)
		each.hire_worker()
	var now := sim.to_save_data()
	var later := loaded.to_save_data()
	for key: String in ["worker_count", "farmsteads", "huts", "mines", "craft_buildings",
			"research", "spent"]:
		_check_equal(_rounded(later[key]).keys() if later[key] is Dictionary else later[key],
				_rounded(now[key]).keys() if now[key] is Dictionary else now[key], key)
	for stock: Variant in [&"food", &"wood"] + balance.minerals + balance.craft_buildings:
		_check_close(loaded.get_stock(stock), sim.get_stock(stock), "same future of %s" % [stock],
				0.05, 8)
	for hex in sim.mines:
		_check_equal(loaded.mines[hex].upgrade_level, sim.mines[hex].upgrade_level, "levels")
	_check_equal(snappedf(loaded.get_work_speed(), 0.01), snappedf(sim.get_work_speed(), 0.01),
			"work speed")
	for hex: Vector2i in sim.farmsteads:
		_check_equal(loaded.get_refund(hex).is_empty(), false, "remembers prices")
		_check_equal(loaded.get_refund(hex), sim.get_refund(hex), "same refund")


func test_loading_skips_things_that_no_longer_exist() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), 4)
	var layout := StartingLayout.generate(terrain, 4, balance.minerals)
	var data := _new_busy_settlement(terrain, layout, balance).to_save_data()
	var idle_before := FarmSim.from_save_data(data, terrain, layout, balance).idle_worker_count
	var removed: Vector2i = data.craft_buildings.keys()[0]
	data.craft_buildings[removed].id = "removed_building"
	data.research["removed_upgrade"] = 3
	var loaded := FarmSim.from_save_data(data, terrain, layout, balance)
	_check_equal(loaded.craft_buildings.has(removed), false, "building left out")
	_check_equal(loaded.idle_worker_count,
			idle_before + data.craft_buildings[removed].workers, "its workers are idle")


func test_damaged_saves_are_set_aside() -> void:
	var path := "user://test_broken.json"
	var broken_path := path + ".broken"
	for content: String in ["", "{", "[]", '{"version": 999, "data": {}}', '{"version": 1}']:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(content)
		file.close()
		_check_equal(SaveFile.read(path), {}, "unusable: %s" % content)
		_check_equal(FileAccess.file_exists(path), false, "moved away")
		_check_equal(FileAccess.get_file_as_string(broken_path), content, "kept")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(broken_path))
	_check_equal(SaveFile.read("user://does_not_exist.json"), {}, "no save")


func test_offline_progress_matches_playing() -> void:
	# A copy, so other tests keep homes that need something.
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres").duplicate()
	balance.homes = []
	balance.hut_needs = null
	_compare_playing_and_away(balance, 0.05, 4)


func test_offline_progress_matches_playing_with_hungry_homes() -> void:
	# Little is made here, so a single harvest more or less matters more.
	_compare_playing_and_away(load("res://game/farm/farm_balance.tres"), 0.1, 20)


func _compare_playing_and_away(balance: FarmBalance, tolerance: float, slack: int) -> void:
	for map_seed: int in [4, 11, 23]:
		var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), map_seed)
		var layout := StartingLayout.generate(terrain, map_seed, balance.minerals)
		var data := _new_busy_settlement(terrain, layout, balance).to_save_data()
		var played := FarmSim.from_save_data(data, terrain, layout, balance)
		var away := FarmSim.from_save_data(data, terrain, layout, balance)
		for i in 1800 * 10:
			played.tick(0.1)
		OfflineProgress.apply(away, 1800.0)
		_check_close(away.food, played.food, "food, seed %d" % map_seed, tolerance, slack)
		_check_close(away.wood, played.wood, "wood, seed %d" % map_seed, tolerance, slack)
		for mineral in balance.minerals:
			_check_close(away.get_mineral_count(mineral), played.get_mineral_count(mineral),
					"%s, seed %d" % [mineral.display_name, map_seed], tolerance, slack)
		# When crafts at different speeds share scarce wood, the averages used while
		# away split it a little differently from playing.
		for definition in balance.craft_buildings:
			_check_close(away.get_product_count(definition), played.get_product_count(definition),
					"%s, seed %d" % [definition.product_name, map_seed], maxf(tolerance, 0.1),
					slack)


func test_offline_crafting_stops_when_ingredients_run_out() -> void:
	var sim := _new_farm()
	var craft := _new_craft()
	var hex := _add_craft_building(sim, craft)
	_staff(sim, hex)
	sim.food = craft.food_per_product * 7 + 2
	OfflineProgress.apply(sim, 24.0 * 3600.0)
	_check_equal(sim.get_product_count(craft), 7, "seven products")
	_check_equal(sim.food >= 0 and sim.food <= 2, true, "never negative")


func test_offline_time_of_zero_or_less_changes_nothing() -> void:
	var sim := _new_farm_with_fields(5)
	_staff(sim, Vector2i.ZERO)
	var before := sim.to_save_data()
	for seconds: float in [0.0, -500.0]:
		OfflineProgress.apply(sim, seconds)
	_check_equal(sim.to_save_data(), before, "unchanged")


func test_terrain_is_repeatable_and_evenly_supplied() -> void:
	var hexes := HexMath.hexes_in_range(Vector2i.ZERO, 5)
	var first := TerrainMap.generate(hexes, 7)
	var second := TerrainMap.generate(hexes, 7)
	_check_equal(first.soil, second.soil, "same seed, same soil")
	_check_equal(first.forests, second.forests, "same seed, same forests")
	_check_equal(first.soil == TerrainMap.generate(hexes, 8).soil, false, "other seed differs")
	var big := HexMath.nearest_hexes(Vector2i.ZERO, 256)
	var expected_counts: Array = []
	for map_seed in 30:
		var map := TerrainMap.generate(big, map_seed)
		for hex in map.mountains:
			_check_equal(map.soil.has(hex) or map.forests.has(hex), false, "bare mountain")
		_check_equal(map.soil.size() + map.mountains.size(), big.size(), "every hex is land")
		# Ranking within each band gives every map exactly the same amounts.
		var counts := {}
		for hex in big:
			var keys: Array[String] = ["mountain" if map.mountains.has(hex)
					else "soil %d" % map.soil[hex]]
			if map.forests.has(hex):
				keys.append("forest")
			for key in keys:
				var band_key := "%d %s" % [map.get_climate(hex), key]
				counts[band_key] = counts.get(band_key, 0) + 1
		if expected_counts.is_empty():
			expected_counts.append(counts)
		_check_equal(counts, expected_counts[0], "same amounts, seed %d" % map_seed)


func test_each_climate_band_has_its_own_land() -> void:
	var climates := TerrainMap.Climate
	var shares := {}
	for map_seed in 10:
		var map := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), map_seed)
		for hex in map.soil.keys() + map.mountains.keys():
			var stats: Dictionary = shares.get_or_add(map.get_climate(hex),
					{"all": 0, "mountain": 0, "forest": 0, "rich": 0, "pieces": 0})
			stats.all += 1
			if map.mountains.has(hex):
				stats.mountain += 1
			else:
				stats.forest += 1 if map.forests.has(hex) else 0
				stats.rich += 1 if map.soil[hex] == TerrainMap.Soil.RICH else 0
	var share := func(climate: TerrainMap.Climate, what: String) -> float:
		return float(shares[climate][what]) / shares[climate].all
	_check_equal(share.call(climates.COLD, "mountain") > 2.0 * share.call(climates.TEMPERATE,
			"mountain"), true, "cold is mountainous")
	_check_equal(share.call(climates.HOT, "forest") < 0.5 * share.call(climates.TEMPERATE,
			"forest"), true, "hot has few trees")
	_check_equal(share.call(climates.HOT, "rich") < 0.3 * share.call(climates.TEMPERATE,
			"rich"), true, "hot has little rich soil")


func test_cold_mountains_break_up_the_land() -> void:
	var map := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), 5)
	var climates := TerrainMap.Climate
	var biggest := {}
	for climate: TerrainMap.Climate in [climates.COLD, climates.TEMPERATE]:
		var open := map.soil.keys().filter(func(hex: Vector2i) -> bool:
			return map.get_climate(hex) == climate)
		biggest[climate] = _largest_patch(open)
	_check_equal(biggest[climates.COLD] < biggest[climates.TEMPERATE], true,
			"smaller open patches in the cold: %s" % [biggest])


func _largest_patch(hexes: Array) -> int:
	var left := {}
	for hex: Vector2i in hexes:
		left[hex] = true
	var largest := 0
	while not left.is_empty():
		var queue: Array = [left.keys()[0]]
		left.erase(queue[0])
		var size := 0
		while not queue.is_empty():
			var hex: Vector2i = queue.pop_back()
			size += 1
			for neighbor in HexMath.neighbors(hex):
				if left.has(neighbor):
					left.erase(neighbor)
					queue.append(neighbor)
		largest = maxi(largest, size)
	return largest


func test_starting_layout_is_always_playable() -> void:
	var hexes := HexMath.nearest_hexes(Vector2i.ZERO, 256)
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	for map_seed in 500:
		var terrain := TerrainMap.generate(hexes, map_seed)
		var layout := StartingLayout.generate(terrain, map_seed, balance.minerals)
		var distance := HexMath.distance(layout.settlement_hex, layout.field_hex)
		_check_equal(distance >= StartingLayout.FIELD_MIN_DISTANCE
				and distance <= StartingLayout.FIELD_MAX_DISTANCE, true, "field distance, seed %d" % map_seed)
		_check_equal(HexMath.distance(layout.settlement_hex, Vector2i.ZERO)
				<= StartingLayout.SETTLEMENT_MAX_DISTANCE, true, "camp near the middle")
		_check_equal(terrain.soil[layout.field_hex], TerrainMap.Soil.NORMAL, "field soil")
		# Wide spacing can leave no room for the last one on a few maps.
		_check_equal(layout.ruins.size() >= StartingLayout.RUIN_COUNT - 1
				and layout.ruins.size() <= StartingLayout.RUIN_COUNT, true,
				"ruins, seed %d" % map_seed)
		_check_equal(layout.caves.size(), StartingLayout.CAVE_COUNT, "caves")
		for mineral in balance.minerals:
			_check_equal(layout.caves.values().count(mineral) >= mineral.guaranteed_caves, true,
					"enough %s" % mineral.display_name)
		for hex in layout.caves:
			_check_equal(terrain.mountains.has(hex), true, "cave in a mountain")
		for hex: Vector2i in [layout.settlement_hex, layout.field_hex] + layout.ruins.keys():
			_check_equal(terrain.soil.has(hex) and not terrain.forests.has(hex), true, "open ground")
		_check_equal(layout.ruins.has(layout.field_hex) or layout.ruins.has(layout.settlement_hex),
				false, "ruins have their own place")
		var by_distance := layout.caves.keys()
		by_distance.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return HexMath.distance(a, layout.settlement_hex) \
					< HexMath.distance(b, layout.settlement_hex))
		var farthest_basic := 0
		for mineral in balance.minerals.filter(
				func(each: MineralDefinition) -> bool:
					return each.guaranteed_caves > 0 and each.is_near_camp):
			for hex: Vector2i in by_distance:
				if layout.caves[hex] == mineral:
					farthest_basic = maxi(farthest_basic,
							HexMath.distance(hex, layout.settlement_hex))
					break
		_check_equal(farthest_basic <= HexMath.distance(by_distance[2], layout.settlement_hex),
				true, "coal and iron in the nearest caves")
		var sim := FarmSim.new(terrain, layout, FarmBalance.new())
		_check_equal(sim.revealed.has(layout.field_hex), true, "field in sight")
		_check_equal(layout.ruins.keys().any(
				func(hex: Vector2i) -> bool: return sim.revealed.has(hex)), true, "ruins in sight")
		_check_equal(sim.get_farmstead_sites().is_empty(), false, "farmstead fits")
		_check_equal(sim.get_lumber_camp_sites().is_empty(), false, "lumber camp fits")
		_check_equal(sim.get_village_sites().size() >= 3, true, "room for huts")
	var terrain := TerrainMap.generate(hexes, 7)
	_check_equal(StartingLayout.generate(terrain, 3).field_hex,
			StartingLayout.generate(terrain, 3).field_hex, "repeatable")


## Normal soil everywhere, with trees only where asked.
func _new_flat_terrain(forest_hexes: Array[Vector2i] = []) -> TerrainMap:
	var terrain := TerrainMap.new()
	for hex in HexMath.hexes_in_range(Vector2i.ZERO, 5):
		terrain.soil[hex] = TerrainMap.Soil.NORMAL
	for hex in forest_hexes:
		terrain.forests[hex] = true
	return terrain


## Camp, field and ruins at the positions in the constants above.
func _new_sim(terrain := _new_flat_terrain()) -> FarmSim:
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	layout.ruins[RUINS] = true
	var sim := FarmSim.new(terrain, layout, _new_mild_balance())
	# Only the tests about sight care about hidden land.
	sim.reveal_around(Vector2i.ZERO, 10)
	return sim


## Like _new_sim, but only what the camp and the field can see is revealed.
func _new_hidden_sim(trees: Array[Vector2i]) -> FarmSim:
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	return FarmSim.new(_new_flat_terrain(trees), layout, _new_mild_balance())


## Adds a farmstead at (0, 0), next to the starting field, and no spare food.
func _new_farm(terrain := _new_flat_terrain()) -> FarmSim:
	var sim := _new_sim(terrain)
	sim.food = sim.get_farmstead_cost()
	sim.buy_farmstead_at(Vector2i.ZERO)
	return sim


## Fills the farmstead's reach before spilling over.
func _new_farm_with_fields(count: int) -> FarmSim:
	var sim := _new_farm()
	while sim.farmland.size() < count:
		var sites := sim.get_expansion_hexes()
		var growing := sites.filter(sim.has_farmstead_in_reach)
		sim.food = sim.get_farmland_cost()
		sim.buy_farmland_at(sites[0] if growing.is_empty() else growing[0])
	return sim


func _hire(sim: FarmSim) -> void:
	sim.food = sim.get_worker_cost()
	_check_equal(sim.hire_worker(), true, "hired")


## Hires one worker and sends them to a building.
func _staff(sim: FarmSim, hex: Vector2i) -> void:
	_hire(sim)
	_check_equal(sim.assign_worker(hex), true, "assigned")


## Unlocks huts the short way and builds one next to the camp.
func _build_hut(sim: FarmSim) -> void:
	sim.lumber_camps[Vector2i(-5, 5)] = FarmSim.GatheringPlace.new()
	sim.food = sim.get_hut_cost()
	sim.wood = sim.get_hut_wood_cost()
	_check_equal(sim.buy_hut_at(sim.get_village_sites()[0]), true, "hut built")


func _new_craft() -> CraftBuildingDefinition:
	var craft := CraftBuildingDefinition.new()
	craft.food_per_product = 5
	return craft


func _new_tier(ability: WorkplaceTier.Ability, amount: float) -> WorkplaceTier:
	var tier := WorkplaceTier.new()
	tier.ability = ability
	tier.amount = amount
	return tier


func _new_material(place: ResearchDefinition.Place, made_by: CraftBuildingDefinition,
		first_at: int, amount: int) -> BuildingMaterial:
	var material := BuildingMaterial.new()
	material.place = place
	material.made_by = made_by
	material.first_at = first_at
	material.amount = amount
	material.growth = 3.0
	return material


func _amounts(source: Dictionary) -> Dictionary[CraftBuildingDefinition, int]:
	var result: Dictionary[CraftBuildingDefinition, int] = {}
	result.assign(source)
	return result


func _new_needs(food: float, wood: float) -> HomeNeeds:
	var needs := HomeNeeds.new()
	needs.food = food
	needs.wood = wood
	return needs


## Default numbers, but with the same climate everywhere, no warmth from
## neighbours, instant carriers and no storage caps, so tests about other rules don't depend on
## where things stand.
func _new_mild_balance() -> FarmBalance:
	var balance := FarmBalance.new()
	_pin_test_numbers(balance)
	balance.cold_heating = 1.0
	balance.hot_heating = 1.0
	balance.cold_growth = 1.0
	balance.hot_growth = 1.0
	balance.camp_warmth = 0.0
	balance.home_warmth = 0.0
	# Carriers that deliver at once; their own tests slow them down again.
	balance.carrier_load = 1_000_000
	balance.carrier_speed = 1000.0
	# Room for anything; the tests about storage set their own caps.
	for storage: String in ["food_storage", "wood_storage", "mineral_storage", "product_storage"]:
		balance.set(storage, 1_000_000_000)
	return balance


## Where two saves differ, or "". Numbers count as equal when they differ only
## in the last digits, which saving can change.
func _find_difference(a: Variant, b: Variant, where := "") -> String:
	if (a is float or a is int) and (b is float or b is int):
		return "" if absf(float(a) - float(b)) <= 0.00001 * maxf(1.0, absf(float(a))) \
				else "%s: %s vs %s" % [where, a, b]
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return "%s: %d keys vs %d" % [where, a.size(), b.size()]
		for key: Variant in a:
			if not b.has(key):
				return "%s: %s missing" % [where, key]
			var inner := _find_difference(a[key], b[key], "%s/%s" % [where, key])
			if not inner.is_empty():
				return inner
		return ""
	if a is Array and b is Array:
		if a.size() != b.size():
			return "%s: %d items vs %d" % [where, a.size(), b.size()]
		for i in a.size():
			var inner := _find_difference(a[i], b[i], "%s/%d" % [where, i])
			if not inner.is_empty():
				return inner
		return ""
	return "" if a == b else "%s: %s vs %s" % [where, a, b]


func _new_mineral_named(id: String) -> MineralDefinition:
	var mineral := MineralDefinition.new()
	mineral.id = StringName(id)
	return mineral


func _improve(sim: FarmSim, hex: Vector2i) -> void:
	var tier := sim.get_next_tier(hex)
	sim.food = maxi(sim.food, sim.get_tier_food_cost(tier))
	sim.wood = maxi(sim.wood, sim.get_tier_wood_cost(tier))
	_check_equal(sim.improve(hex), true, "improved")


func _new_home(housing: int,
		product_costs: Dictionary[CraftBuildingDefinition, int]) -> HomeDefinition:
	var home := HomeDefinition.new()
	home.housing = housing
	home.product_costs = product_costs
	return home


## Adds an research to the sim's balance.
func _new_research(sim: FarmSim, effect: ResearchDefinition.Effect, amount: float,
		paid_with: CraftBuildingDefinition) -> ResearchDefinition:
	var research := ResearchDefinition.new()
	research.effect = effect
	research.amount_per_level = amount
	research.paid_with = paid_with
	sim.balance.research.append(research)
	return research


func _add_craft_building(sim: FarmSim, craft: CraftBuildingDefinition) -> Vector2i:
	if sim.huts.is_empty():
		_build_hut(sim)
	sim.food = sim.get_craft_building_cost(craft)
	sim.wood = sim.get_craft_building_wood_cost(craft)
	var site := sim.get_village_sites()[0]
	_check_equal(sim.buy_craft_building_at(site, craft), true, "craft building placed")
	return site


## Gives the settlement one level of an effect without paying for it.
func _research_once(sim: FarmSim, effect: ResearchDefinition.Effect, amount: float) -> void:
	var craft := _new_craft()
	_add_craft_building(sim, craft)
	_buy_once(sim, _new_research(sim, effect, amount, craft))


func _buy_once(sim: FarmSim, research: ResearchDefinition) -> void:
	sim._products[research.paid_with] = sim.get_research_cost(research)
	_check_equal(sim.buy_research(research), true, "research bought")


## Every kind of building, all staffed, with some stock of everything.
func _new_busy_settlement(terrain: TerrainMap, layout: StartingLayout,
		balance: FarmBalance) -> FarmSim:
	var sim := FarmSim.new(terrain, layout, balance)
	var refill := func() -> void:
		sim.food = 1_000_000
		sim.wood = 1_000_000
		for definition in balance.craft_buildings:
			sim._products[definition] = 10_000
	refill.call()
	sim.buy_farmstead_at(sim.get_farmstead_sites()[0])
	sim.hire_worker()
	sim.explore_ruins(sim.ruins.keys().filter(
			func(hex: Vector2i) -> bool: return sim.revealed.has(hex))[0])
	sim.reveal_around(Vector2i.ZERO, 12)
	sim.buy_lumber_camp_at(sim.get_lumber_camp_sites()[0])
	for i in 5:
		refill.call()
		sim.buy_hut_at(sim.get_village_sites()[0])
	for hex in sim.get_unexplored_caves():
		refill.call()
		sim.explore_cave(hex)
		refill.call()
		sim.build_mine(hex)
	for definition in balance.craft_buildings:
		refill.call()
		sim.buy_craft_building_at(sim.get_village_sites()[0], definition)
	for research in balance.research:
		refill.call()
		sim.buy_research(research)
	# Last, because fields could take the room the village needs.
	for i in 14:
		refill.call()
		var growing := sim.get_expansion_hexes().filter(sim.has_farmstead_in_reach)
		if not growing.is_empty():
			sim.buy_farmland_at(growing[0])
	for i in 16:
		refill.call()
		sim.hire_worker()
	for hexes: Array in [sim.huts.keys(), sim.farmsteads.keys(), sim.lumber_camps.keys(),
			sim.mines.keys(), sim.craft_buildings.keys()]:
		for hex: Vector2i in hexes:
			refill.call()
			sim.improve(hex)
	for hexes: Array in [sim.farmsteads.keys(), sim.lumber_camps.keys(), sim.mines.keys(),
			sim.craft_buildings.keys(), sim.farmsteads.keys(), sim.farmsteads.keys(),
			sim.farmsteads.keys()]:
		for hex: Vector2i in hexes:
			sim.assign_worker(hex)
	# Different levels, so a building that ignores them shows up.
	var level := 10
	for workplaces: Dictionary in [sim.farmsteads, sim.lumber_camps, sim.mines, sim.craft_buildings]:
		for workplace: FarmSim.Workplace in workplaces.values():
			workplace.upgrade_level = level
			level += 5
	sim.food = 500
	sim.wood = 300
	for definition in balance.craft_buildings:
		sim._products[definition] = 3
	for hex in sim.mines:
		sim.mines[hex].second_progress = 0.5
	_advance(sim, 7.3)
	return sim


func _measure_food(sim: FarmSim) -> int:
	_advance(sim, 10.0)
	sim.food = 0
	_advance(sim, 60.0)
	return sim.food


func _add_camp(sim: FarmSim, hex: Vector2i) -> void:
	sim.are_lumber_camps_unlocked = true
	sim.food = sim.get_lumber_camp_cost()
	sim.wood = sim.get_lumber_camp_wood_cost()
	_check_equal(sim.buy_lumber_camp_at(hex), true, "camp built")


func _advance(sim: FarmSim, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		sim.tick(TICK)


## JSON keeps about 14 digits of a float, so the last ones can differ.
func _rounded(value: Variant) -> Variant:
	if value is float:
		return snappedf(value, 0.00001)
	if value is Array:
		return value.map(_rounded)
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[key] = _rounded(value[key])
		return result
	return value


## Allows a share of the expected number, or a few pieces for small ones.
func _check_close(actual: int, expected: int, what: String, tolerance := 0.05, slack := 4) -> void:
	if absi(actual - expected) > maxi(roundi(expected * tolerance), slack):
		_failures += 1
		printerr("  %s: expected about %d, got %d" % [what, expected, actual])


func _check_near(actual: float, expected: float, what: String) -> void:
	_check_equal(is_equal_approx(actual, expected), true, "%s: %f, expected %f" % [what, actual, expected])


func _check_equal(actual: Variant, expected: Variant, what: String) -> void:
	if actual != expected:
		_failures += 1
		printerr("  %s: expected %s, got %s" % [what, expected, actual])


## Script errors stop a test early and engine errors only print a message.
## Neither fails a check, so errors are counted separately.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			count += 1


# The tests were written for these numbers. Pinning them here keeps tuning the
# game's defaults from breaking tests that are about rules, not balance.
func _pin_test_numbers(balance: FarmBalance) -> void:
	balance.farmland_base_cost = 12
	balance.farmland_cost_growth = 1.2
	balance.farmland_cost_per_farmstead = 3.0
	balance.first_farmstead_cost = 24
	balance.farmstead_base_cost = 150
	balance.farmstead_base_wood_cost = 15
	balance.ruins_sight = 4
	balance.camp_reach = 2
	balance.camp_base_cost = 120
	balance.camp_base_wood_cost = 10
	balance.hut_housing = 3
