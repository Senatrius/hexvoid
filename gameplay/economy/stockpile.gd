class_name Stockpile extends RefCounted

var resources: Dictionary[StringName, int] = {}

func get_amount(resource_id: StringName) -> int:
	return resources.get(resource_id, 0)

func set_amount(resource_id: StringName, amount: int) -> void:
	resources[resource_id] = maxi(amount, 0)

func has(resource_id: StringName, amount: int) -> bool:
	return get_amount(resource_id) >= amount

func add(resource_id: StringName, amount: int) -> void:
	set_amount(resource_id, get_amount(resource_id) + amount)

func take(resource_id: StringName, amount: int) -> bool:
	if not has(resource_id, amount):
		return false
	else:
		add(resource_id, -amount)
		return true
