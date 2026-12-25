class_name BuildingInstance extends RefCounted
## One building on the map. Only holds what is true for every kind; systems keep
## what only they need, such as cooldowns or a chosen recipe, themselves.

## Changes when it is rebuilt into the next tier.
var definition: BuildingDef
var position: Vector2i
var worker_count := 0
## Upgrade levels bought for this one building.
var level := 0
## How much of the next piece or batch is done, from 0.0 to 1.0.
var progress := 0.0
## Part of the town around the camp. Others need a carrier.
var is_in_town := false


func _init(def: BuildingDef, pos: Vector2i) -> void:
	definition = def
	position = pos


func add_worker() -> void:
	worker_count += 1


func remove_worker() -> void:
	assert(worker_count > 0, "No workers assigned")
	worker_count -= 1


## Whether its goods have to be carried to the camp.
func needs_carrier() -> bool:
	return definition.has_workers() and not is_in_town
