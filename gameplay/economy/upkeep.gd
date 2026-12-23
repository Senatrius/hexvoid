class_name Upkeep extends RefCounted

var total_upkeep: Dictionary[ResourceDef, float] = {}

func get_upkeep(buildings: Array) -> void:
	for building in buildings:
		print(building)
