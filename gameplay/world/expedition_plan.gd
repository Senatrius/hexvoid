class_name ExpeditionPlan extends RefCounted
## What the player wants to send: how many workers, and what goes on the wagons.

var workers := 0
## How many wagons are loaded with what. Nothing is listed with none.
var wagons: Dictionary[ResourceDef, int] = {}
## What a new settlement will be for. Doesn't matter where people live already.
var calling: CallingDef


func get_wagon_count() -> int:
	var count := 0
	for resource in wagons:
		count += wagons[resource]
	return count


func change_wagons(resource: ResourceDef, by: int) -> void:
	var count: int = wagons.get(resource, 0) + by
	if count > 0:
		wagons[resource] = count
	else:
		wagons.erase(resource)
