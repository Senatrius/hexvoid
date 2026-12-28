class_name HexOutline
## The line around the outside of a group of hexes.


## Every side of the outline, as the hex inside and the hex outside of it. Gaps that
## the hexes close in completely have no outline. [param barriers] close it as well:
## there is none towards them or towards what lies behind them.
static func get_sides(hexes: Dictionary[Vector2i, bool],
		barriers: Dictionary[Vector2i, bool] = {}) -> Array[Array]:
	var sides: Array[Array] = []
	if hexes.is_empty():
		return sides
	var outside := _find_outside(hexes, barriers)
	for hex in hexes:
		for near in HexMath.neighbors(hex):
			if outside.has(near):
				sides.append([hex, near])
	return sides


# Spreads from a corner over everything around the hexes, with some to spare.
static func _find_outside(hexes: Dictionary[Vector2i, bool],
		barriers: Dictionary[Vector2i, bool]) -> Dictionary[Vector2i, bool]:
	var area := Rect2i(hexes.keys()[0], Vector2i.ONE)
	for hex in hexes:
		area = area.merge(Rect2i(hex, Vector2i.ONE))
	# Barriers further out would only cut off the corner this starts from.
	var inner := area.grow(1)
	area = area.grow(2)
	var outside: Dictionary[Vector2i, bool] = {area.position: true}
	var open: Array[Vector2i] = [area.position]
	while not open.is_empty():
		for near in HexMath.neighbors(open.pop_back()):
			if area.has_point(near) and not hexes.has(near) and not outside.has(near) \
					and not (barriers.has(near) and inner.has_point(near)):
				outside[near] = true
				open.append(near)
	return outside
