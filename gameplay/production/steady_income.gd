class_name SteadyIncome extends RefCounted
## What buildings bring in all by themselves, such as the stories told around the
## fire. Goes straight into the camp's stock.

var _buildings: Buildings
var _storage: CampStorage


func _init(buildings: Buildings, storage: CampStorage) -> void:
	_buildings = buildings
	_storage = storage


func tick(delta: float) -> void:
	_storage.store_all(Amounts.times(get_per_minute(), delta / 60.0))


func get_per_minute() -> Dictionary[ResourceDef, float]:
	var total: Dictionary[ResourceDef, float] = {}
	for building in _buildings.get_all():
		Amounts.add_all(total, building.definition.income)
	return total
