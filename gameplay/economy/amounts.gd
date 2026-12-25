class_name Amounts extends RefCounted
## Sums with amounts by resource, as costs, loads and rewards all are.

## Keeps absurdly high prices within what can still be written as a whole number.
const MOST := 1e15


static func add(to: Dictionary[ResourceDef, float], resource: ResourceDef, amount: float) -> void:
	to[resource] = to.get(resource, 0.0) + amount


static func add_all(to: Dictionary[ResourceDef, float],
		amounts: Dictionary[ResourceDef, float]) -> void:
	for resource in amounts:
		add(to, resource, amounts[resource])


## Takes away up to [param amount] and returns how much that was. Nothing is ever
## left at zero.
static func take(from: Dictionary[ResourceDef, float], resource: ResourceDef,
		amount: float) -> float:
	var taken := minf(amount, from.get(resource, 0.0))
	from[resource] = from.get(resource, 0.0) - taken
	if from[resource] <= Stockpile.CLOSE_ENOUGH:
		from.erase(resource)
	return taken


static func times(amounts: Dictionary[ResourceDef, float],
		factor: float) -> Dictionary[ResourceDef, float]:
	var result: Dictionary[ResourceDef, float] = {}
	for resource in amounts:
		result[resource] = amounts[resource] * factor
	return result


## A price: whole numbers, and nothing that costs nothing.
static func rounded_up(amounts: Dictionary[ResourceDef, float]) -> Dictionary[ResourceDef, float]:
	var result: Dictionary[ResourceDef, float] = {}
	for resource in amounts:
		if amounts[resource] > 0.0:
			# The tiny step down keeps 12.0000001 from becoming 13.
			result[resource] = ceilf(minf(amounts[resource], MOST) - Stockpile.CLOSE_ENOUGH)
	return result


static func total(amounts: Dictionary[ResourceDef, float]) -> float:
	var result := 0.0
	for amount: float in amounts.values():
		result += amount
	return result


## Saves hold ids, never resources.
static func to_save_data(amounts: Dictionary[ResourceDef, float]) -> Dictionary:
	var data := {}
	for resource in amounts:
		data[String(resource.id)] = amounts[resource]
	return data


## Leaves out what no longer exists in the game.
static func from_save_data(data: Dictionary, catalog: Catalog) -> Dictionary[ResourceDef, float]:
	var amounts: Dictionary[ResourceDef, float] = {}
	for id: String in data:
		if catalog.resources.has(StringName(id)):
			amounts[catalog.resources[StringName(id)]] = data[id]
	return amounts
