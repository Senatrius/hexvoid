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


func test_more_farmsteads_cost_more_but_make_fields_cheaper() -> void:
	var sim := _new_farm_with_fields(9)
	var field_cost := sim.get_farmland_cost()
	var food_cost := sim.get_farmstead_cost()
	_check_equal(sim.get_farmstead_wood_cost() > 0, true, "second one needs wood")
	sim.food = food_cost
	sim.wood = sim.get_farmstead_wood_cost()
	_check_equal(sim.buy_farmstead_at(Vector2i(-4, 3)), true, "second farmstead")
	_check_equal([sim.food, sim.wood], [0, 0], "both spent")
	_check_equal(sim.get_farmstead_cost() > food_cost, true, "third costs more")
	_check_equal(sim.get_farmland_cost() < field_cost, true, "fields got cheaper")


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
	var craft := _new_craft([])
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
	_check_equal(sim.get_craft_building_cost(_new_craft([])), craft.base_food_cost,
			"other kinds have their own price")


func test_craft_workers_use_resources_and_wait_without_them() -> void:
	var sim := _new_farm()
	var craft := _new_craft([])
	var hex := _add_craft_building(sim, craft)
	_staff(sim, hex)
	sim.food = craft.food_per_product * 3
	sim.wood = 0
	_advance(sim, craft.seconds_per_product * 5.0 + 0.1)
	_check_equal(sim.get_product_count(craft), 3, "three products")
	_check_equal(sim.food, 0, "food used up, never negative")


func test_upgrades_cost_products_and_stop_at_the_last_level() -> void:
	var upgrade := _new_upgrade(UpgradeDefinition.Effect.HUT_HOUSING, 1.0)
	upgrade.max_level = 2
	var craft := _new_craft([upgrade])
	var sim := _new_farm()
	sim._products[craft] = 1000
	_check_equal(sim.buy_upgrade(craft, upgrade), false, "building not standing yet")
	_add_craft_building(sim, craft)
	var cost := sim.get_upgrade_cost(upgrade)
	sim._products[craft] = cost - 1
	_check_equal(sim.buy_upgrade(craft, upgrade), false, "too few products")
	sim._products[craft] = cost
	_check_equal(sim.buy_upgrade(craft, upgrade), true, "exact cost")
	_check_equal(sim.get_product_count(craft), 0, "products spent")
	_check_equal(sim.get_upgrade_cost(upgrade) > cost, true, "next level costs more")
	sim._products[craft] = 1000
	_check_equal(sim.buy_upgrade(craft, upgrade), true, "last level")
	_check_equal(sim.buy_upgrade(craft, upgrade), false, "nothing left")


func test_upgrades_are_only_sold_at_their_own_building() -> void:
	var upgrade := _new_upgrade(UpgradeDefinition.Effect.HUT_HOUSING, 1.0)
	var seller := _new_craft([upgrade])
	var other := _new_craft([])
	var sim := _new_farm()
	_add_craft_building(sim, seller)
	_add_craft_building(sim, other)
	sim._products[other] = 1000
	_check_equal(sim.buy_upgrade(other, upgrade), false, "wrong building")
	_check_equal(sim.buy_upgrade(seller, upgrade), false, "other products don't count")


func test_every_upgrade_effect_changes_the_rules() -> void:
	var effects := UpgradeDefinition.Effect
	var sim := _new_farm()
	var balance := sim.balance
	_upgrade_once(sim, effects.GROWTH_SPEED, 1.0)
	_check_equal(sim.get_grow_seconds(), balance.grow_seconds / 2.0, "growth speed")
	_upgrade_once(sim, effects.SOIL_YIELD, 1.0)
	_check_equal(sim.get_food_per_harvest(FIELD), balance.normal_soil_food * 2, "yield")
	_upgrade_once(sim, effects.FARMSTEAD_REACH, 1.0)
	_check_equal(sim.get_farmstead_reach(), balance.farmstead_reach + 1, "reach")
	_check_equal(sim.has_farmstead_in_reach(Vector2i(3, 0)), true, "reach is used")
	_upgrade_once(sim, effects.HARVEST_SPEED, 1.0)
	_check_equal(sim.get_harvest_seconds(), balance.worker_harvest_seconds / 2.0, "harvest speed")
	_upgrade_once(sim, effects.WOOD_PER_CHOP, 1.0)
	_check_equal(sim.get_wood_per_chop(), balance.wood_per_chop + 1, "wood")
	var housing := sim.get_housing()
	_upgrade_once(sim, effects.HUT_HOUSING, 1.0)
	_check_equal(sim.get_housing(), housing + sim.huts.size(), "room in every hut")
	var mineral := MineralDefinition.new()
	_upgrade_once(sim, effects.MINING_SPEED, 1.0)
	_check_equal(sim.get_mining_seconds(mineral), mineral.seconds_per_piece / 2.0, "mining")
	_upgrade_once(sim, effects.CHOP_SPEED, 1.0)
	_check_equal(sim.get_chop_seconds(), balance.worker_chop_seconds / 2.0, "chopping")
	var craft := _new_craft([])
	_upgrade_once(sim, effects.CRAFT_SPEED, 1.0)
	_check_equal(sim.get_craft_seconds(craft), craft.seconds_per_product / 2.0, "crafting")
	var worker_cost := sim.get_worker_cost()
	_upgrade_once(sim, effects.WORKER_PRICE, 1.0)
	_check_equal(sim.get_worker_cost(), worker_cost / 2, "worker price")
	var hex := _add_craft_building(sim, craft)
	_upgrade_once(sim, effects.CRAFT_CLICKS, 1.0)
	sim.food = 1000
	sim.work(hex)
	_check_equal(is_equal_approx(sim.craft_buildings[hex].progress,
			2.0 / craft.clicks_per_product), true, "craft clicks")


func test_growth_upgrade_leaves_clicks_alone() -> void:
	var sim := _new_farm()
	_upgrade_once(sim, UpgradeDefinition.Effect.GROWTH_SPEED, 9.0)
	sim.farmland[FIELD] = 0.0
	sim.work(FIELD)
	_check_equal(sim.farmland[FIELD], 1.0 / sim.balance.farmland_clicks, "same share per click")


## Guards the real data files against typos and half-filled entries.
func test_craft_building_files_are_complete() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	_check_equal(balance.craft_buildings.is_empty(), false, "has craft buildings")
	var used_effects: Dictionary[UpgradeDefinition.Effect, bool] = {}
	var last_housing := balance.hut_housing
	for home in balance.homes:
		_check_equal(home.display_name.is_empty() or home.map_letter.is_empty(), false, "home names")
		_check_equal(home.housing > last_housing, true, "%s is bigger" % home.display_name)
		last_housing = home.housing
		for product in home.product_costs:
			_check_equal(balance.craft_buildings.has(product), true, "its materials can be made")
	var used_ids: Dictionary[StringName, bool] = {}
	var definitions: Array[Resource] = []
	definitions.append_array(balance.minerals)
	definitions.append_array(balance.craft_buildings)
	for craft in balance.craft_buildings:
		definitions.append_array(craft.upgrades)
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
		_check_equal(craft.upgrades.is_empty(), false, "offers upgrades")
		for upgrade in craft.upgrades:
			_check_equal(upgrade.display_name.is_empty() or upgrade.description.is_empty(), false,
					"texts in %s" % upgrade.resource_path)
			_check_equal(used_effects.has(upgrade.effect), false, "one upgrade per effect")
			used_effects[upgrade.effect] = true


func test_homes_improve_step_by_step() -> void:
	var smelter := _new_craft([])
	var goldsmith := _new_craft([])
	var house := _new_home(7, {smelter: 10})
	var manor := _new_home(15, {smelter: 40, goldsmith: 10})
	var sim := _new_farm()
	sim.balance.homes = [house, manor]
	_build_hut(sim)
	var hex: Vector2i = sim.huts.keys()[0]
	var rest := sim.balance.settlement_housing
	_check_equal(sim.are_homes_unlocked(), false, "nobody makes iron bars yet")
	_add_craft_building(sim, smelter)
	_check_equal(sim.are_homes_unlocked(), true, "known with the first smelter")

	sim.food = house.food_cost
	sim.wood = house.wood_cost
	sim._products = {smelter: 9, goldsmith: 0}
	_check_equal(sim.improve_home(hex), false, "one bar short")
	sim._products[smelter] = 10
	_check_equal(sim.improve_home(SETTLEMENT), false, "not a home")
	_check_equal(sim.improve_home(hex), true, "house built")
	_check_equal([sim.food, sim.wood, sim._products[smelter]], [0, 0, 0], "everything spent")
	_check_equal(sim.get_housing(), rest + 7, "room in a house")

	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim._products = {smelter: 1000, goldsmith: 9}
	_check_equal(sim.improve_home(hex), false, "jewelry missing")
	sim._products[goldsmith] = 10
	_check_equal(sim.improve_home(hex), true, "manor built")
	_check_equal(sim.get_housing(), rest + 15, "room in a manor")
	_check_equal(sim.improve_home(hex), false, "nothing better")


func test_each_better_home_makes_the_next_one_pricier() -> void:
	var smelter := _new_craft([])
	var house := _new_home(7, {smelter: 10})
	var sim := _new_farm()
	sim.balance.homes = [house]
	for i in 2:
		_build_hut(sim)
	_add_craft_building(sim, smelter)
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim._products[smelter] = 1000
	sim.improve_home(sim.huts.keys()[0])
	_check_equal(sim.get_home_food_cost(house) > house.food_cost, true, "food")
	_check_equal(sim.get_home_wood_cost(house) > house.wood_cost, true, "wood")
	_check_equal(sim.get_home_product_cost(house, smelter) > 10, true, "bars")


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
	var craft := _new_craft([])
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
	var craft := _new_craft([])
	var hex := _add_craft_building(sim, craft)
	_staff(sim, hex)
	sim.food = 1000
	_advance(sim, craft.seconds_per_product * 0.5)
	for i in ceili(craft.clicks_per_product * 0.5):
		sim.work(hex)
	_check_equal(sim.get_product_count(craft), 1, "half by the worker, half by clicks")


func test_craft_workers_are_spread_over_buildings_of_a_kind() -> void:
	var sim := _new_farm()
	var craft := _new_craft([])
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
	var tools := _new_craft([])
	var sim := _new_farm()
	sim.balance.mining_equipment = tools
	sim._caves = {CAVE: iron}
	sim.food = 1_000_000
	sim.wood = 1_000_000
	sim._products[tools] = 1_000_000
	_check_equal(sim.build_mine(CAVE), false, "rich, but not explored yet")
	sim.food = sim.get_cave_cost()
	sim._products[tools] = sim.get_cave_equipment_cost() - 1
	_check_equal(sim.explore_cave(CAVE), false, "too few tools")
	_check_equal(sim.is_mineral_discovered(iron), false, "contents unknown")
	sim._products[tools] += 1
	_check_equal(sim.explore_cave(CAVE), true, "explored")
	_check_equal([sim.food, sim.get_product_count(tools)], [0, 0], "costs paid")
	_check_equal(sim.is_mineral_discovered(iron), true, "contents known")
	_check_equal(sim.explore_cave(CAVE), false, "only once")

	sim.food = sim.get_mine_cost()
	sim.wood = sim.get_mine_wood_cost()
	sim._products[tools] = sim.get_mine_equipment_cost()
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
	var smelter := _new_craft([])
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
	_check_equal(_rounded(loaded.to_save_data()), _rounded(sim.to_save_data()), "same settlement")
	# Both have to play on identically, which catches state nobody saved.
	for each: FarmSim in [sim, loaded]:
		_advance(each, 90.0)
		each.hire_worker()
	_check_equal(_rounded(loaded.to_save_data()), _rounded(sim.to_save_data()), "same future")


func test_loading_skips_things_that_no_longer_exist() -> void:
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), 4)
	var layout := StartingLayout.generate(terrain, 4, balance.minerals)
	var data := _new_busy_settlement(terrain, layout, balance).to_save_data()
	var idle_before := FarmSim.from_save_data(data, terrain, layout, balance).idle_worker_count
	var removed: Vector2i = data.craft_buildings.keys()[0]
	data.craft_buildings[removed].id = "removed_building"
	data.upgrades["removed_upgrade"] = 3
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
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	for map_seed: int in [4, 11, 23]:
		var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 256), map_seed)
		var layout := StartingLayout.generate(terrain, map_seed, balance.minerals)
		var data := _new_busy_settlement(terrain, layout, balance).to_save_data()
		var played := FarmSim.from_save_data(data, terrain, layout, balance)
		var away := FarmSim.from_save_data(data, terrain, layout, balance)
		for i in 1800 * 10:
			played.tick(0.1)
		OfflineProgress.apply(away, 1800.0)
		_check_close(away.food, played.food, "food, seed %d" % map_seed)
		_check_close(away.wood, played.wood, "wood, seed %d" % map_seed)
		for mineral in balance.minerals:
			_check_close(away.get_mineral_count(mineral), played.get_mineral_count(mineral),
					"%s, seed %d" % [mineral.display_name, map_seed])
		for definition in balance.craft_buildings:
			_check_close(away.get_product_count(definition), played.get_product_count(definition),
					"%s, seed %d" % [definition.product_name, map_seed])


func test_offline_crafting_stops_when_ingredients_run_out() -> void:
	var sim := _new_farm()
	var craft := _new_craft([])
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
	for map_seed in 50:
		var map := TerrainMap.generate(hexes, map_seed)
		_check_equal(map.mountains.size(), 11, "mountain hexes")
		_check_equal(map.soil.size(), 80, "every other hex has soil")
		_check_equal(map.soil.values().count(TerrainMap.Soil.RICH), 16, "rich hexes")
		_check_equal(map.soil.values().count(TerrainMap.Soil.POOR), 24, "poor hexes")
		_check_equal(map.forests.size(), 24, "forest hexes")
		for hex in map.mountains:
			_check_equal(map.soil.has(hex) or map.forests.has(hex), false, "bare mountain")


func test_starting_layout_is_always_playable() -> void:
	var hexes := HexMath.nearest_hexes(Vector2i.ZERO, 256)
	var balance: FarmBalance = load("res://game/farm/farm_balance.tres")
	for map_seed in 500:
		var terrain := TerrainMap.generate(hexes, map_seed)
		var layout := StartingLayout.generate(terrain, map_seed, balance.minerals)
		var distance := HexMath.distance(layout.settlement_hex, layout.field_hex)
		_check_equal(distance in [3, 4], true, "field distance, seed %d" % map_seed)
		_check_equal(HexMath.distance(layout.settlement_hex, Vector2i.ZERO)
				<= StartingLayout.SETTLEMENT_MAX_DISTANCE, true, "camp near the middle")
		_check_equal(terrain.soil[layout.field_hex], TerrainMap.Soil.NORMAL, "field soil")
		_check_equal(layout.ruins.size(), StartingLayout.RUIN_COUNT, "ruins, seed %d" % map_seed)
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
	var sim := FarmSim.new(terrain, layout, FarmBalance.new())
	# Only the tests about sight care about hidden land.
	sim.reveal_around(Vector2i.ZERO, 10)
	return sim


## Like _new_sim, but only what the camp and the field can see is revealed.
func _new_hidden_sim(trees: Array[Vector2i]) -> FarmSim:
	var layout := StartingLayout.new()
	layout.settlement_hex = SETTLEMENT
	layout.field_hex = FIELD
	return FarmSim.new(_new_flat_terrain(trees), layout, FarmBalance.new())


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


func _new_craft(upgrades: Array[UpgradeDefinition]) -> CraftBuildingDefinition:
	var craft := CraftBuildingDefinition.new()
	craft.food_per_product = 5
	craft.upgrades = upgrades
	return craft


func _new_home(housing: int,
		product_costs: Dictionary[CraftBuildingDefinition, int]) -> HomeDefinition:
	var home := HomeDefinition.new()
	home.housing = housing
	home.product_costs = product_costs
	return home


func _new_upgrade(effect: UpgradeDefinition.Effect, amount: float) -> UpgradeDefinition:
	var upgrade := UpgradeDefinition.new()
	upgrade.effect = effect
	upgrade.amount_per_level = amount
	return upgrade


func _add_craft_building(sim: FarmSim, craft: CraftBuildingDefinition) -> Vector2i:
	if sim.huts.is_empty():
		_build_hut(sim)
	sim.food = sim.get_craft_building_cost(craft)
	sim.wood = sim.get_craft_building_wood_cost(craft)
	var site := sim.get_village_sites()[0]
	_check_equal(sim.buy_craft_building_at(site, craft), true, "craft building placed")
	return site


## Gives the settlement one level of an effect without paying for it.
func _upgrade_once(sim: FarmSim, effect: UpgradeDefinition.Effect, amount: float) -> void:
	var upgrade := _new_upgrade(effect, amount)
	var craft := _new_craft([upgrade])
	_add_craft_building(sim, craft)
	sim._products[craft] = sim.get_upgrade_cost(upgrade)
	_check_equal(sim.buy_upgrade(craft, upgrade), true, "upgrade bought")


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
	for i in 14:
		refill.call()
		var growing := sim.get_expansion_hexes().filter(sim.has_farmstead_in_reach)
		if not growing.is_empty():
			sim.buy_farmland_at(growing[0])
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
		sim.buy_upgrade(definition, definition.upgrades[0])
	for i in 16:
		refill.call()
		sim.hire_worker()
	refill.call()
	sim.improve_home(sim.huts.keys()[0])
	for hexes: Array in [sim.farmsteads.keys(), sim.lumber_camps.keys(), sim.mines.keys(),
			sim.craft_buildings.keys(), sim.farmsteads.keys(), sim.farmsteads.keys()]:
		for hex: Vector2i in hexes:
			sim.assign_worker(hex)
	sim.food = 500
	sim.wood = 300
	for definition in balance.craft_buildings:
		sim._products[definition] = 3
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
		return snappedf(value, 0.000001)
	if value is Array:
		return value.map(_rounded)
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[key] = _rounded(value[key])
		return result
	return value


## Allows 5 percent, or a few pieces for small numbers.
func _check_close(actual: int, expected: int, what: String) -> void:
	if absi(actual - expected) > maxi(roundi(expected * 0.05), 4):
		_failures += 1
		printerr("  %s: expected about %d, got %d" % [what, expected, actual])


func _check_equal(actual: Variant, expected: Variant, what: String) -> void:
	if actual != expected:
		_failures += 1
		printerr("  %s: expected %s, got %s" % [what, expected, actual])


## A script error stops a test early without failing any check, so errors are
## counted separately.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			count += 1
