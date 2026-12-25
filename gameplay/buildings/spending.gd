class_name Spending extends RefCounted
## Remembers what everything on the map cost, upgrades included, so that taking it
## down can give a part of it back.

var _rules: BuildingRules
var _spent: Dictionary[Vector2i, Dictionary] = {}


func _init(rules: BuildingRules) -> void:
	_rules = rules


func remember(hex: Vector2i, cost: Dictionary[ResourceDef, float]) -> void:
	if not _spent.has(hex):
		_spent[hex] = {} as Dictionary[ResourceDef, float]
	Amounts.add_all(_spent[hex], cost)


func forget(hex: Vector2i) -> void:
	_spent.erase(hex)


func get_refund(hex: Vector2i) -> Dictionary[ResourceDef, float]:
	var refund: Dictionary[ResourceDef, float] = {}
	var spent: Dictionary = _spent.get(hex, {})
	for resource: ResourceDef in spent:
		var amount := floorf(spent[resource] * _rules.refund_share + Stockpile.CLOSE_ENOUGH)
		if amount > 0.0:
			refund[resource] = amount
	return refund


func to_save_data() -> Dictionary:
	var data := {}
	for hex in _spent:
		data[hex] = Amounts.to_save_data(_spent[hex])
	return data


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for hex: Vector2i in data:
		_spent[hex] = Amounts.from_save_data(data[hex], catalog)
