class_name CampStorage extends Stockpile
## What a settlement has. Holds only so much of each resource; what comes in
## beyond that is lost.

## Resources the settlement has had at least once. Things that cost something
## else aren't shown yet.
var known: Dictionary[StringName, bool] = {}

var _buildings: Buildings
var _map: WorldMap
var _rules: StorageRules
var _capacities: Dictionary[ResourceDef, float] = {}


func _init(buildings: Buildings, map: WorldMap, rules: StorageRules) -> void:
	_buildings = buildings
	_map = map
	_rules = rules
	buildings.changed.connect(_forget_capacities)


func set_amount(resource_id: StringName, amount: float) -> void:
	super(resource_id, amount)
	if amount > 0.0:
		known[resource_id] = true


func is_known(cost: Dictionary[ResourceDef, float]) -> bool:
	return cost.keys().all(func(resource: ResourceDef) -> bool: return known.has(resource.id))


func get_capacity(resource: ResourceDef) -> float:
	if not _capacities.has(resource):
		_capacities[resource] = _work_out_capacity(resource)
	return _capacities[resource]


func get_room(resource: ResourceDef) -> float:
	return maxf(get_capacity(resource) - get_amount(resource.id), 0.0)


## Adds what fits and returns how much that was. A stock that is above its cap,
## after a storehouse was taken down, keeps what it has.
func store(resource: ResourceDef, amount: float) -> float:
	var added := minf(amount, get_room(resource))
	if added > 0.0:
		add(resource.id, added)
	return added


func store_all(amounts: Dictionary[ResourceDef, float]) -> void:
	for resource in amounts:
		store(resource, amounts[resource])


func to_save_data() -> Dictionary:
	return {"amounts": Dictionary(resources), "known": known.keys()}


func load_save_data(data: Dictionary) -> void:
	resources.assign(data.amounts)
	for id: StringName in data.known:
		known[id] = true


func _forget_capacities() -> void:
	_capacities.clear()


func _work_out_capacity(resource: ResourceDef) -> float:
	var capacity := _rules.base_capacity * resource.storage_scale
	var factor := 1.0
	for building in _buildings.get_all():
		var spec := building.definition.storage
		if spec == null:
			continue
		capacity += spec.capacity.get(resource, 0.0)
		var strength := 1.0
		if resource.is_food():
			# Natural cold storage makes nearby storehouses count for more.
			strength += _map.get_landmark_strength(
					building.position, LandmarkDef.Effect.FOOD_STORE)
		factor *= pow(spec.factor, strength)
	return minf(roundf(capacity * factor), Amounts.MOST)
