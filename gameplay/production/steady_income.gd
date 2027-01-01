class_name SteadyIncome extends RefCounted
## What buildings bring in all by themselves, such as the stories told around the
## fire, and what everyone there learns in passing. Goes straight into the camp's stock.

var _buildings: Buildings
var _storage: CampStorage
var _workforce: Workforce
var _modifiers: Modifiers
var _knowledge: ResourceDef


func _init(buildings: Buildings, storage: CampStorage, workforce: Workforce,
		modifiers: Modifiers, knowledge: ResourceDef) -> void:
	_buildings = buildings
	_storage = storage
	_workforce = workforce
	_modifiers = modifiers
	_knowledge = knowledge


func tick(delta: float) -> void:
	_storage.store_all(Amounts.times(get_per_minute(), delta / 60.0))


func get_per_minute() -> Dictionary[ResourceDef, float]:
	var total: Dictionary[ResourceDef, float] = {}
	for building in _buildings.get_all():
		Amounts.add_all(total, Amounts.times(building.definition.income, _modifiers.get_factor(
				ModifierDef.Stat.STEADY_INCOME, building.definition, building.position)))
	var learned := _modifiers.get_sum(ModifierDef.Stat.WORKER_KNOWLEDGE)
	if learned > 0.0:
		Amounts.add(total, _knowledge, learned * _workforce.count
				* _modifiers.get_factor(ModifierDef.Stat.STEADY_INCOME))
	return total
