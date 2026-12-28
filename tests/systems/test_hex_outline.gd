extends TestCase

const MIDDLE := Vector2i(4, -2)


func test_one_hex_has_six_sides() -> void:
	check(HexOutline.get_sides({}).is_empty(), "nothing has none")
	var sides := HexOutline.get_sides(_make_set([MIDDLE]))
	check_equal(sides.size(), 6, "one hex")
	for side in sides:
		check_equal(side[0], MIDDLE, "from inside")
		check(HexMath.neighbors(MIDDLE).has(side[1]), "to outside")


func test_gaps_inside_have_no_outline() -> void:
	var whole := _make_set(HexMath.hexes_in_range(MIDDLE, 1))
	check_equal(HexOutline.get_sides(whole).size(), 18, "around seven hexes")
	whole.erase(MIDDLE)
	check_equal(HexOutline.get_sides(whole).size(), 18, "the same with a hole")
	whole.erase(MIDDLE + Vector2i(1, 0))
	# Three less outside, two next to the opening and five around the middle more.
	check_equal(HexOutline.get_sides(whole).size(), 22, "but not once that is open")


func test_barriers_close_the_outline() -> void:
	# A ring with an opening to the right, where the barrier stands.
	var barrier := MIDDLE + Vector2i(1, 0)
	var ring := _make_set(HexMath.neighbors(MIDDLE))
	ring.erase(barrier)
	var sides := HexOutline.get_sides(ring, _make_set([barrier]))
	check_equal(sides.size(), 15, "18 less the three sides of the barrier")
	for side in sides:
		check(side[1] != barrier and side[1] != MIDDLE, "none towards it or behind it")


func test_barriers_all_around_leave_nothing_open() -> void:
	var sides := HexOutline.get_sides(_make_set([MIDDLE]),
			_make_set(HexMath.hexes_in_range(MIDDLE, 9)))
	check(sides.is_empty(), "closed in by mountains")


func _make_set(hexes: Array[Vector2i]) -> Dictionary[Vector2i, bool]:
	var result: Dictionary[Vector2i, bool] = {}
	for hex in hexes:
		result[hex] = true
	return result
