extends SceneTree
## Headless rule tests. Run from the project folder:
##   godot --headless -s res://tests/run_tests.gd
## Exits with code 1 if anything fails. Every method named test_* is run.

const TICK := 1.0 / 60.0

var _failures := 0


func _initialize() -> void:
	var count := 0
	for method in get_method_list():
		var method_name: String = method.name
		if method_name.begins_with("test_"):
			count += 1
			var failures_before := _failures
			call(method_name)
			print("%s  %s" % ["ok  " if _failures == failures_before else "FAIL", method_name])
	print("%d tests, %d failed checks" % [count, _failures])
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


func test_line_visits_hexes_in_order_without_gaps() -> void:
	var start := HexMath.to_pixel(Vector2i(-4, 0), 32.0)
	var straight := HexMath.hexes_on_line(start, HexMath.to_pixel(Vector2i(4, 0), 32.0), 32.0)
	_check_equal(straight.size(), 9, "straight row length")
	for target in HexMath.hexes_in_range(Vector2i.ZERO, 5):
		var line := HexMath.hexes_on_line(start, HexMath.to_pixel(target, 32.0), 32.0)
		_check_equal(line.front(), Vector2i(-4, 0), "starts at the start")
		_check_equal(line.back(), target, "ends at the end")
		for i in range(1, line.size()):
			_check_equal(HexMath.distance(line[i - 1], line[i]), 1, "no gaps")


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
	_check_equal(sim.food, sim.balance.food_per_harvest, "food gained")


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
	_check_equal(sim.hire_worker(), true, "hired")
	_advance(sim, sim.balance.worker_harvest_seconds * 10.0 + 0.1)
	_check_equal(sim.food, 10 * sim.balance.food_per_harvest, "ten harvests")


func test_workers_take_turns_between_fields() -> void:
	var sim := _new_farm_with_fields(5)
	sim.food = 1000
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


func _new_sim() -> FarmSim:
	return FarmSim.new(HexMath.hexes_in_range(Vector2i.ZERO, 5), FarmBalance.new())


## A farmstead with its first farmland at (1, 0).
func _new_farm() -> FarmSim:
	var sim := _new_sim()
	sim.place_farmstead(Vector2i.ZERO)
	sim.buy_farmland_at(Vector2i(1, 0))
	return sim


func _new_farm_with_fields(count: int) -> FarmSim:
	var sim := _new_farm()
	while sim.farmland.size() < count:
		sim.food = sim.get_farmland_cost()
		sim.buy_farmland_at(sim.get_expansion_hexes()[0])
	return sim


func _advance(sim: FarmSim, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		sim.tick(TICK)


func _check_equal(actual: Variant, expected: Variant, what: String) -> void:
	if actual != expected:
		_failures += 1
		printerr("  %s: expected %s, got %s" % [what, expected, actual])
