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

## Whether there is enough of everything in a cost, as written in the data files.
func can_pay(cost: Dictionary[ResourceDef, float]) -> bool:
	for resource in cost:
		if not has(resource.id, cost[resource]):
			return false
	return true

## Takes a whole cost, or nothing at all if some of it is missing.
func pay(cost: Dictionary[ResourceDef, float]) -> bool:
	if not can_pay(cost):
		return false
	for resource in cost:
		add(resource.id, -cost[resource])
	return true

func add_all(amounts: Dictionary[ResourceDef, float]) -> void:
	for resource in amounts:
		add(resource.id, amounts[resource])
