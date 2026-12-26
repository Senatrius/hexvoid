class_name Journey extends RefCounted
## A trip over the map of the world: which regions it passes and how long it still
## takes. Goes on while the game is closed.

## The regions on the way, the start first and the target last.
var way: Array[Vector2i] = []
var seconds_left := 0.0
var seconds_total := 0.0


func _init(on_way: Array[Vector2i], seconds: float) -> void:
	way = on_way
	seconds_left = seconds
	seconds_total = seconds


func get_start() -> Vector2i:
	return way[0]


func get_target() -> Vector2i:
	return way[-1]


## From 0.0 when it begins to 1.0 when it is over.
func get_progress() -> float:
	return clampf(1.0 - seconds_left / seconds_total, 0.0, 1.0)


## Goes on and returns whether it is over.
func tick(delta: float) -> bool:
	seconds_left -= delta
	return seconds_left <= 0.0


func to_save_data() -> Dictionary:
	return {"way": way, "seconds_left": seconds_left, "seconds_total": seconds_total}


## Null if a region on the way no longer exists.
static func from_save_data(data: Dictionary, map: WorldMap) -> Journey:
	var saved_way: Array[Vector2i] = []
	saved_way.assign(data.way)
	if saved_way.is_empty() or not saved_way.all(
			func(hex: Vector2i) -> bool: return map.regions.has(hex)):
		return null
	var journey := Journey.new(saved_way, data.seconds_total)
	journey.seconds_left = data.seconds_left
	return journey
