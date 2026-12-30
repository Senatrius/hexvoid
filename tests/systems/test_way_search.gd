extends TestCase

const FAR := Vector2i(6, 0)

# What steps cost where they don't cost 1.0.
var steps: Dictionary[Vector2i, float] = {}


func test_it_goes_around_what_is_dear() -> void:
	var search := WaySearch.new(Vector2i.ZERO, _get_step)
	check_equal(search.find(FAR).size(), 7, "straight there")
	check_equal(search.get_cost(FAR), 6.0, "one for each step")
	steps[Vector2i(3, 0)] = 5.0
	search = WaySearch.new(Vector2i.ZERO, _get_step)
	var way := search.find(FAR)
	check(not way.has(Vector2i(3, 0)), "around it")
	check_equal(search.get_cost(FAR), 7.0, "one step more")
	check_equal(way.front(), FAR, "from the start")
	check_equal(way.back(), Vector2i.ZERO, "to the end")


func test_many_ways_to_the_same_place() -> void:
	var search := WaySearch.new(Vector2i.ZERO, _get_step)
	for hex: Vector2i in [FAR, Vector2i(1, 1), Vector2i(-4, 2), Vector2i(2, 0)]:
		check_equal(search.find(hex).size(), HexMath.distance(hex, Vector2i.ZERO) + 1,
				"%s, whatever was found before" % hex)


func test_nobody_gets_out_of_a_wall() -> void:
	for hex in HexMath.neighbors(FAR):
		steps[hex] = INF
	steps[FAR] = INF
	check(WaySearch.new(Vector2i.ZERO, _get_step).find(FAR).is_empty(), "closed in")
	steps.erase(FAR + Vector2i(-1, 0))
	check(not WaySearch.new(Vector2i.ZERO, _get_step).find(FAR).is_empty(),
			"starting in a building is fine")


# Nothing beyond ten hexes, or it would look forever.
func _get_step(hex: Vector2i) -> float:
	return steps.get(hex, 1.0 if HexMath.distance(hex, Vector2i.ZERO) <= 10 else INF)
