extends TestCase


func test_pixel_conversion_round_trips() -> void:
	for hex in HexMath.hexes_in_range(Vector2i.ZERO, 8):
		var center := HexMath.to_pixel(hex, 32.0)
		check_equal(HexMath.from_pixel(center, 32.0), hex, "center")
		for corner in HexMath.corners(center, 32.0 * 0.95):
			check_equal(HexMath.from_pixel(corner, 32.0), hex, "near corner")


func test_range_and_distance() -> void:
	check_equal(HexMath.hexes_in_range(Vector2i.ZERO, 5).size(), 91, "radius 5")
	check_equal(HexMath.distance(Vector2i(-2, 0), Vector2i(1, 1)), 4, "distance")
	check_equal(HexMath.nearest_hexes(Vector2i.ZERO, 100).size(), 100, "any number")
