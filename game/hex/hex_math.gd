class_name HexMath
extends RefCounted
## Pure maths for a pointy-top hex grid.
##
## Hexes are axial coordinates stored in a Vector2i, where x is q and y is r.
## Nothing here knows about the scene tree, so simulation and rendering share it.

const NEIGHBOR_OFFSETS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]

const SQRT_3 := 1.7320508075688772


static func neighbors(hex: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for offset in NEIGHBOR_OFFSETS:
		result.append(hex + offset)
	return result


## Number of steps between two hexes.
static func distance(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x + d.y))


## Every hex within [param radius] steps of [param center], including the center.
static func hexes_in_range(center: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for q in range(-radius, radius + 1):
		for r in range(maxi(-radius, -q - radius), mini(radius, -q + radius) + 1):
			result.append(center + Vector2i(q, r))
	return result


## Center of a hex. [param size] is the distance from the center to a corner.
static func to_pixel(hex: Vector2i, size: float) -> Vector2:
	return Vector2(size * SQRT_3 * (hex.x + hex.y * 0.5), size * 1.5 * hex.y)


## The hex that contains a point. Inverse of [method to_pixel].
static func from_pixel(point: Vector2, size: float) -> Vector2i:
	var r := (2.0 / 3.0) * point.y / size
	var q := point.x / (SQRT_3 * size) - r * 0.5
	return _round_axial(q, r)


## Every hex a straight line passes through, in order. Hexes the line only
## grazes near a corner may be left out.
static func hexes_on_line(from: Vector2, to: Vector2, size: float) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var steps := maxi(ceili(from.distance_to(to) / (size * 0.25)), 1)
	for i in steps + 1:
		var hex := from_pixel(from.lerp(to, float(i) / steps), size)
		if result.is_empty() or result.back() != hex:
			result.append(hex)
	return result


static func corners(center: Vector2, size: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 6:
		points.append(center + Vector2.from_angle(deg_to_rad(60.0 * i - 30.0)) * size)
	return points


# Rounding q and r separately picks the wrong hex near corners, so all three
# cube axes are rounded and the one with the largest error is recomputed.
static func _round_axial(q: float, r: float) -> Vector2i:
	var s := -q - r
	var rounded_q := roundf(q)
	var rounded_r := roundf(r)
	var rounded_s := roundf(s)
	var error_q := absf(rounded_q - q)
	var error_r := absf(rounded_r - r)
	var error_s := absf(rounded_s - s)
	if error_q > error_r and error_q > error_s:
		rounded_q = -rounded_r - rounded_s
	elif error_r > error_s:
		rounded_r = -rounded_q - rounded_s
	return Vector2i(int(rounded_q), int(rounded_r))
