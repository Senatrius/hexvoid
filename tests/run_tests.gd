extends SceneTree
## Headless rule tests. Run from the project folder:
##   godot --headless -s res://tests/run_tests.gd
## Exits with code 1 if a check fails or a script error occurs. Every method named test_* is run.

const TICK := 1.0 / 60.0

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


func test_farmstead_is_placed_once_and_on_the_map() -> void:
	var sim := _new_sim()
	_check_equal(sim.place_farmstead(Vector2i(99, 0)), false, "off the map")
	_check_equal(sim.buy_farmland_at(Vector2i(1, 0)), false, "farmland before farmstead")
	_check_equal(sim.place_farmstead(Vector2i.ZERO), true, "first farmstead")
	_check_equal(sim.place_farmstead(Vector2i(1, 0)), false, "second farmstead")


func test_farmland_must_touch_the_farm() -> void:
	var sim := _new_farm()
	sim.food = 1000
	_check_equal(sim.buy_farmland_at(Vector2i(3, 0)), false, "gap")
	_check_equal(sim.buy_farmland_at(Vector2i.ZERO), false, "on farmstead")
	_check_equal(sim.buy_farmland_at(Vector2i(1, 0)), false, "on farmland")
	_check_equal(sim.buy_farmland_at(Vector2i(2, 0)), true, "next to farmland")


func test_farmland_costs_food_and_gets_pricier() -> void:
	var sim := _new_farm()
	_check_equal(sim.food, 0, "first farmland is free")
	var cost := sim.get_farmland_cost()
	sim.food = cost - 1
	_check_equal(sim.buy_farmland_at(Vector2i(2, 0)), false, "too poor")
	sim.food = cost
	_check_equal(sim.buy_farmland_at(Vector2i(2, 0)), true, "exact cost")
	_check_equal(sim.food, 0, "food spent")
	_check_equal(sim.get_farmland_cost() > cost, true, "next one costs more")


func test_only_ripe_farmland_can_be_harvested() -> void:
	var sim := _new_farm()
	var field := Vector2i(1, 0)
	_advance(sim, sim.balance.grow_seconds * 0.9)
	_check_equal(sim.harvest(field), false, "still growing")
	_advance(sim, sim.balance.grow_seconds * 0.2)
	_check_equal(sim.harvest(field), true, "ripe")
	_check_equal(sim.food, sim.balance.normal_soil_food, "food gained")


func test_harvested_farmland_has_to_regrow() -> void:
	var sim := _new_farm()
	var field := Vector2i(1, 0)
	_advance(sim, sim.balance.grow_seconds + 0.1)
	sim.harvest(field)
	_check_equal(sim.harvest(field), false, "right after harvesting")
	_advance(sim, sim.balance.grow_seconds + 0.1)
	_check_equal(sim.harvest(field), true, "after regrowing")


func test_worker_harvests_alone_at_its_own_pace() -> void:
	# Plenty of ripe farmland, so only the worker's speed limits the result.
	var sim := _new_farm_with_fields(10)
	_advance(sim, sim.balance.grow_seconds + 0.1)
	sim.food = sim.get_worker_cost()
	sim.wood = sim.get_worker_wood_cost()
	_check_equal(sim.hire_worker(), true, "hired")
	_advance(sim, sim.balance.worker_harvest_seconds * 10.0 + 0.1)
	_check_equal(sim.food, 10 * sim.balance.normal_soil_food, "ten harvests")


func test_workers_take_turns_between_fields() -> void:
	var sim := _new_farm_with_fields(5)
	sim.food = 1000
	sim.wood = 1000
	sim.hire_worker()
	_advance(sim, sim.balance.grow_seconds + 0.1)
	var visited: Dictionary[Vector2i, bool] = {}
	sim.harvested.connect(func(hex: Vector2i, _by_worker: bool) -> void: visited[hex] = true)
	_advance(sim, sim.balance.worker_harvest_seconds * 5.0 + 0.1)
	_check_equal(visited.size(), 5, "every field")


func test_farm_can_fill_the_map_then_stops() -> void:
	var sim := _new_farm_with_fields(90)
	_check_equal(sim.farmland.size(), 90, "every hex but the farmstead")
	_check_equal(sim.farmland.has(sim.farmstead_hex), false, "farmstead kept")
	sim.food = 1_000_000_000
	_check_equal(sim.can_buy_farmland(), false, "nothing left to buy")


func test_soil_decides_the_yield() -> void:
	var terrain := _new_flat_terrain()
	terrain.soil[Vector2i(1, 0)] = TerrainMap.Soil.POOR
	terrain.soil[Vector2i(0, 1)] = TerrainMap.Soil.RICH
	var sim := _new_farm(terrain)
	sim.food = sim.get_farmland_cost()
	sim.buy_farmland_at(Vector2i(0, 1))
	_advance(sim, sim.balance.grow_seconds + 0.1)
	sim.harvest(Vector2i(1, 0))
	_check_equal(sim.food, sim.balance.poor_soil_food, "poor")
	sim.food = 0
	sim.harvest(Vector2i(0, 1))
	_check_equal(sim.food, sim.balance.rich_soil_food, "rich")


func test_only_forest_next_to_the_farm_can_be_chopped() -> void:
	var sim := _new_farm(_new_flat_terrain([Vector2i(2, 0), Vector2i(3, 0)]))
	_check_equal(sim.chop(Vector2i(3, 0)), false, "out of reach")
	_check_equal(sim.chop(Vector2i(2, 0)), true, "next to farmland")
	_check_equal(sim.wood, sim.balance.wood_per_chop, "wood gained")


func test_chopped_forest_grows_back() -> void:
	var forest := Vector2i(2, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	sim.chop(forest)
	_advance(sim, sim.balance.forest_regrow_seconds * 0.9)
	_check_equal(sim.chop(forest), false, "still growing")
	_advance(sim, sim.balance.forest_regrow_seconds * 0.2)
	_check_equal(sim.chop(forest), true, "grown back")


func test_clearing_forest_gives_wood_once_and_removes_it() -> void:
	var forest := Vector2i(2, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	sim.food = sim.get_farmland_cost()
	_check_equal(sim.buy_farmland_at(forest), true, "forest can become farmland")
	_check_equal(sim.wood, sim.balance.wood_from_clearing, "clearing wood")
	_check_equal(sim.forests.has(forest), false, "forest gone")


func test_chopping_before_clearing_gives_no_bonus() -> void:
	var forest := Vector2i(2, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	sim.chop(forest)
	sim.food = sim.get_farmland_cost()
	sim.buy_farmland_at(forest)
	_check_equal(sim.wood, sim.balance.wood_per_chop, "only the chop counts")


func test_clicks_grow_farmland_and_the_last_one_harvests() -> void:
	var sim := _new_farm()
	var field := Vector2i(1, 0)
	for i in sim.balance.farmland_clicks - 1:
		_check_equal(sim.work(field), true, "click counts")
	_check_equal(sim.food, 0, "one click short")
	sim.work(field)
	_check_equal(sim.food, sim.balance.normal_soil_food, "harvested by the last click")
	_check_equal(sim.farmland[field], 0.0, "bare again")


func test_every_click_count_is_exact() -> void:
	# Shares like 1/3 or 1/49 don't add up to exactly 1.0 in floating point.
	for clicks in range(1, 200):
		var sim := _new_farm()
		sim.balance.farmland_clicks = clicks
		for i in clicks - 1:
			sim.work(Vector2i(1, 0))
		_check_equal(sim.food, 0, "%d clicks, one short" % clicks)
		sim.work(Vector2i(1, 0))
		_check_equal(sim.food, sim.balance.normal_soil_food, "%d clicks" % clicks)


func test_one_click_gathers_grown_land() -> void:
	var sim := _new_farm(_new_flat_terrain([Vector2i(2, 0)]))
	_advance(sim, sim.balance.grow_seconds + 0.1)
	sim.work(Vector2i(1, 0))
	sim.work(Vector2i(2, 0))
	_check_equal(sim.food, sim.balance.normal_soil_food, "food")
	_check_equal(sim.wood, sim.balance.wood_per_chop, "wood")


func test_clicks_regrow_forest_only_in_reach() -> void:
	var near := Vector2i(2, 0)
	var far := Vector2i(4, 0)
	var sim := _new_farm(_new_flat_terrain([near, far]))
	_check_equal(sim.work(far), false, "out of reach")
	_check_equal(sim.work(Vector2i(-3, 0)), false, "empty land")
	sim.work(near)
	for i in sim.balance.forest_clicks:
		sim.work(near)
	_check_equal(sim.wood, 2 * sim.balance.wood_per_chop, "chopped twice")


func test_farmstead_needs_open_ground() -> void:
	var sim := FarmSim.new(_new_flat_terrain([Vector2i.ZERO]), FarmBalance.new())
	_check_equal(sim.place_farmstead(Vector2i.ZERO), false, "on forest")
	_check_equal(sim.place_farmstead(Vector2i(1, 0)), true, "on open ground")


func test_workers_cost_food_and_wood() -> void:
	var sim := _new_farm()
	sim.food = sim.get_worker_cost()
	sim.wood = sim.get_worker_wood_cost() - 1
	_check_equal(sim.hire_worker(), false, "too little wood")
	sim.wood += 1
	_check_equal(sim.hire_worker(), true, "exact cost")
	_check_equal([sim.food, sim.wood], [0, 0], "both spent")


func test_camp_cost_and_placement() -> void:
	var sim := _new_farm(_new_flat_terrain([Vector2i(-3, 0)]))
	var site := Vector2i(-2, 0)
	sim.food = sim.get_lumber_camp_cost()
	sim.wood = sim.get_lumber_camp_wood_cost() - 1
	_check_equal(sim.buy_lumber_camp_at(site), false, "too little wood")
	sim.wood += 1
	_check_equal(sim.buy_lumber_camp_at(Vector2i(-3, 0)), false, "on forest")
	_check_equal(sim.buy_lumber_camp_at(Vector2i.ZERO), false, "on farmstead")
	_check_equal(sim.buy_lumber_camp_at(Vector2i(1, 0)), false, "on farmland")
	_check_equal(sim.buy_lumber_camp_at(Vector2i(3, 0)), false, "no forest in reach")
	_check_equal(sim.buy_lumber_camp_at(site), true, "valid site")
	_check_equal([sim.food, sim.wood], [0, 0], "both spent")
	sim.food = 1000
	_check_equal(sim.buy_farmland_at(site), false, "farmland can't replace a camp")


func test_camp_chops_only_forests_in_reach() -> void:
	# The first two forests are 1 and 2 hexes from the camp, the last one 3.
	var sim := _new_farm(_new_flat_terrain([Vector2i(-3, 0), Vector2i(-4, 0), Vector2i(-5, 0)]))
	_add_camp(sim, Vector2i(-2, 0))
	_advance(sim, sim.balance.camp_chop_seconds * 3.0 + 0.1)
	_check_equal(sim.wood, 2 * sim.balance.wood_per_chop, "two chops")
	_check_equal(sim.forests[Vector2i(-5, 0)], 1.0, "far forest untouched")


func test_camp_speed_is_the_limit_with_many_forests() -> void:
	var forests := HexMath.hexes_in_range(Vector2i(-3, 0), 2)
	forests.erase(Vector2i(-3, 0))
	forests.erase(Vector2i(-1, 0))
	var sim := _new_farm(_new_flat_terrain(forests))
	_add_camp(sim, Vector2i(-3, 0))
	_advance(sim, sim.balance.camp_chop_seconds * 20.0 + 0.1)
	_check_equal(sim.wood, 20 * sim.balance.wood_per_chop, "twenty chops")


func test_camps_sharing_forests_do_not_double_the_wood() -> void:
	var forests: Array[Vector2i] = [Vector2i(-3, 0), Vector2i(-3, 1)]
	var alone := _new_farm(_new_flat_terrain(forests))
	_add_camp(alone, Vector2i(-2, 0))
	var shared := _new_farm(_new_flat_terrain(forests))
	_add_camp(shared, Vector2i(-2, 0))
	_add_camp(shared, Vector2i(-4, 1))
	_advance(alone, 125.0)
	_advance(shared, 125.0)
	_check_equal(shared.wood <= alone.wood + forests.size(), true, "regrowth is the limit")


func test_camp_survives_losing_its_forests() -> void:
	var forest := Vector2i(2, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	_add_camp(sim, Vector2i(3, 0))
	sim.food = sim.get_farmland_cost()
	sim.buy_farmland_at(forest)
	sim.wood = 0
	_advance(sim, 30.0)
	_check_equal(sim.wood, 0, "nothing left to chop")


func test_camp_lets_the_player_chop_distant_forest() -> void:
	var forest := Vector2i(-4, 0)
	var sim := _new_farm(_new_flat_terrain([forest]))
	_check_equal(sim.chop(forest), false, "before the camp")
	_add_camp(sim, Vector2i(-2, 0))
	_check_equal(sim.chop(forest), true, "with the camp")


func test_terrain_is_repeatable_and_evenly_supplied() -> void:
	var hexes := HexMath.hexes_in_range(Vector2i.ZERO, 5)
	var first := TerrainMap.generate(hexes, 7)
	var second := TerrainMap.generate(hexes, 7)
	_check_equal(first.soil, second.soil, "same seed, same soil")
	_check_equal(first.forests, second.forests, "same seed, same forests")
	_check_equal(first.soil == TerrainMap.generate(hexes, 8).soil, false, "other seed differs")
	for map_seed in 50:
		var map := TerrainMap.generate(hexes, map_seed)
		_check_equal(map.soil.size(), 91, "every hex has soil")
		_check_equal(map.soil.values().count(TerrainMap.Soil.RICH), 18, "rich hexes")
		_check_equal(map.soil.values().count(TerrainMap.Soil.POOR), 27, "poor hexes")
		_check_equal(map.forests.size(), 27, "forest hexes")


## Normal soil everywhere, with trees only where asked.
func _new_flat_terrain(forest_hexes: Array[Vector2i] = []) -> TerrainMap:
	var terrain := TerrainMap.new()
	for hex in HexMath.hexes_in_range(Vector2i.ZERO, 5):
		terrain.soil[hex] = TerrainMap.Soil.NORMAL
	for hex in forest_hexes:
		terrain.forests[hex] = true
	return terrain


func _new_sim(terrain := _new_flat_terrain()) -> FarmSim:
	return FarmSim.new(terrain, FarmBalance.new())


## A farmstead with its first farmland at (1, 0).
func _new_farm(terrain := _new_flat_terrain()) -> FarmSim:
	var sim := _new_sim(terrain)
	sim.place_farmstead(Vector2i.ZERO)
	sim.buy_farmland_at(Vector2i(1, 0))
	return sim


func _new_farm_with_fields(count: int) -> FarmSim:
	var sim := _new_farm()
	while sim.farmland.size() < count:
		sim.food = sim.get_farmland_cost()
		sim.buy_farmland_at(sim.get_expansion_hexes()[0])
	return sim


func _add_camp(sim: FarmSim, hex: Vector2i) -> void:
	sim.food = sim.get_lumber_camp_cost()
	sim.wood = sim.get_lumber_camp_wood_cost()
	_check_equal(sim.buy_lumber_camp_at(hex), true, "camp built")


func _advance(sim: FarmSim, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		sim.tick(TICK)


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
