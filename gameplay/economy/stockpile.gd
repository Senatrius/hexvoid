class_name Stockpile extends RefCounted

var resources: Dictionary[StringName, float] = {}

func get_amount(resource_id: StringName) -> float:
	return resources.get(resource_id, 0)

func set_amount(resource_id: StringName, amount: float) -> void:
	resources[resource_id] = maxf(amount, 0)

func has(resource_id: StringName, amount: float) -> bool:
	return get_amount(resource_id) >= amount

func add(resource_id: StringName, amount: float) -> void:
	set_amount(resource_id, get_amount(resource_id) + amount)

func take(resource_id: StringName, amount: float) -> bool:
	if not has(resource_id, amount):
		return false
	else:
		add(resource_id, -amount)
		return true
