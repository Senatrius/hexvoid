class_name Income extends RefCounted
## What a settlement gains per minute, all upkeep and ingredients taken off, and how
## long something would have to be saved for.

const NEVER := 1e9

var per_minute: Dictionary[ResourceDef, float] = {}
## What a single worker could make, for resources that nobody makes now.
var _possible: Dictionary[ResourceDef, float] = {}


func _init(settlement: Settlement) -> void:
	for building in settlement.buildings.get_workplaces():
		Amounts.add_all(per_minute, get_output(settlement, building))
		_note_possible(get_output_of_one(settlement, building))
		if building.definition.production != null:
			for other in settlement.production.get_recipes(building):
				_note_possible(_get_output_of_recipe(settlement, building, other))
			var recipe := settlement.production.get_recipe(building)
			var batches := building.worker_count * 60.0 / recipe.seconds \
					* settlement.work_speed.get_speed(building)
			Amounts.add_all(per_minute, Amounts.times(
					settlement.production.get_input(building, recipe), -batches))
	Amounts.add_all(per_minute, settlement.steady_income.get_per_minute())
	Amounts.add_all(per_minute, Amounts.times(settlement.upkeep.get_all_needs(), -1.0))


static func get_output(settlement: Settlement,
		building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	if building.definition.production != null:
		return settlement.production.get_output_per_minute(building)
	if building.definition.is_mine():
		return settlement.mining.get_output_per_minute(building)
	return settlement.gathering.get_output_per_minute(building)


## What the building would make with a single worker in it.
static func get_output_of_one(settlement: Settlement,
		building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	var before := building.worker_count
	building.worker_count = 1
	var output := get_output(settlement, building)
	building.worker_count = before
	return output


## [constant NEVER] for what the camp can't even hold.
func get_minutes_until(cost: Dictionary[ResourceDef, float], storage: CampStorage) -> float:
	var minutes := 0.0
	for resource in cost:
		if cost[resource] > storage.get_capacity(resource):
			return NEVER
		var missing := cost[resource] - storage.get_amount(resource.id)
		if missing > Stockpile.CLOSE_ENOUGH:
			var gain := maxf(per_minute.get(resource, 0.0), _possible.get(resource, 0.0))
			minutes = maxf(minutes, NEVER if gain <= 0.0 else missing / gain)
	return minutes


## Whether no more is coming of something and there is little left: a fifth of what
## fits, or less than [param enough].
func is_running_out(resource: ResourceDef, storage: CampStorage, enough := INF) -> bool:
	return per_minute.get(resource, 0.0) <= 0.0 and storage.get_amount(resource.id) \
			< minf(0.2 * storage.get_capacity(resource), enough)


func _note_possible(output: Dictionary[ResourceDef, float]) -> void:
	for resource in output:
		_possible[resource] = maxf(_possible.get(resource, 0.0), output[resource])


# A single worker's, also for a recipe that isn't picked now.
static func _get_output_of_recipe(settlement: Settlement, building: BuildingInstance,
		recipe: RecipeDef) -> Dictionary[ResourceDef, float]:
	return Amounts.times(recipe.output, building.definition.production.output_factor
			* settlement.work_speed.get_output_factor(building)
			* settlement.work_speed.get_speed(building) * 60.0 / recipe.seconds)
