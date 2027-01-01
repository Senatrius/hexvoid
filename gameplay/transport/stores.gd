class_name Stores extends RefCounted
## What lies at buildings outside the town: goods waiting for a carrier, and goods
## brought there to be used. Gathering and production only know these, not the
## carriers.

var _modifiers: Modifiers
var _rules: TransportRules
var _goods: Dictionary[Vector2i, Dictionary] = {}


func _init(buildings: Buildings, modifiers: Modifiers, rules: TransportRules) -> void:
	_modifiers = modifiers
	_rules = rules
	buildings.removed.connect(_on_building_removed)


## Most that the carrier of the building there takes. Stores hold a few loads.
func get_carrier_load(hex: Vector2i) -> float:
	return roundf(_rules.carrier_load
			* _modifiers.get_factor(ModifierDef.Stat.CARRIER_LOAD, null, hex))


func get_capacity(hex: Vector2i) -> float:
	return get_carrier_load(hex) * _rules.store_loads


## Everything on a hex. Changing it changes the store.
func get_goods(hex: Vector2i) -> Dictionary[ResourceDef, float]:
	if not _goods.has(hex):
		_goods[hex] = {} as Dictionary[ResourceDef, float]
	return _goods[hex]


func get_amount(hex: Vector2i, resource: ResourceDef) -> float:
	return get_goods(hex).get(resource, 0.0)


func get_total(hex: Vector2i) -> float:
	return Amounts.total(get_goods(hex))


## Whether workers can go on. The last batch may go a little over.
func has_room(hex: Vector2i) -> bool:
	return get_total(hex) < get_capacity(hex)


func add(hex: Vector2i, amounts: Dictionary[ResourceDef, float]) -> void:
	Amounts.add_all(get_goods(hex), amounts)


func to_save_data() -> Dictionary:
	var data := {}
	for hex in _goods:
		if not _goods[hex].is_empty():
			data[hex] = Amounts.to_save_data(_goods[hex])
	return data


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for hex: Vector2i in data:
		_goods[hex] = Amounts.from_save_data(data[hex], catalog)


func _on_building_removed(hex: Vector2i) -> void:
	_goods.erase(hex)
