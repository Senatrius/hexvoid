class_name Traffic extends RefCounted
## How often carriers walk over hexes, and which steps they take from one hex to
## the next. Either once, or per second.

var hexes: Dictionary[Vector2i, float] = {}
## By [method get_step].
var steps: Dictionary[Vector4i, float] = {}


## One name for the step between two hexes next to each other, whichever way it is
## walked: first one hex, then the other.
static func get_step(a: Vector2i, b: Vector2i) -> Vector4i:
	return Vector4i(a.x, a.y, b.x, b.y) if a < b else Vector4i(b.x, b.y, a.x, a.y)


static func get_step_ends(step: Vector4i) -> Array[Vector2i]:
	return [Vector2i(step.x, step.y), Vector2i(step.z, step.w)]


## Walks [param way] from end to end, [param times] times. The buildings at both
## ends and the town are no road, but the steps up to them are.
func add_way(way: Array[Vector2i], buildings: Buildings, times := 1.0) -> void:
	for i in way.size() - 1:
		if i > 0 and not buildings.is_town(way[i]):
			hexes[way[i]] = hexes.get(way[i], 0.0) + times
		if not (buildings.is_town(way[i]) and buildings.is_town(way[i + 1])):
			var step := get_step(way[i], way[i + 1])
			steps[step] = steps.get(step, 0.0) + times
