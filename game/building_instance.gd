class_name BuildingInstance extends RefCounted

var definition: BuildingDef
var position: Vector2i
var worker_count: int = 0
var level: int = 0
var progress: float = 0.0

func _init(def: BuildingDef, pos: Vector2i) -> void:
	definition = def
	position = pos

func add_worker() -> int:
	worker_count += 1

	return worker_count

func remove_worker() -> int:
	assert(worker_count > 0, "No workers assigned")
	worker_count -= 1

	return worker_count

func level_up() -> int:
	level += 1

	return level

func reset_progress() -> void:
	progress = 0.0

func increase_progress(amount: float) -> void:
	progress += amount
