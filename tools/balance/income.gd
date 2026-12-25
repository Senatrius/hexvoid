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
		var by_one := get_output_of_one(settlement, building)
		for resource in by_one:
			_possible[resource] = maxf(_possible.get(resource, 0.0), by_one[resource])
		if building.definition.production != null:
			var recipe := settlement.production.get_recipe(building)
			var batches := building.worker_count * 60.0 / recipe.seconds \
					* settlement.work_speed.get_speed(building)
			Amounts.add_all(per_minute, Amounts.times(recipe.input, -batches))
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


func get_minutes_until(cost: Dictionary[ResourceDef, float], storage: CampStorage) -> float:
	var minutes := 0.0
	for resource in cost:
		var missing := cost[resource] - storage.get_amount(resource.id)
		if missing > Stockpile.CLOSE_ENOUGH:
			var gain := maxf(per_minute.get(resource, 0.0), _possible.get(resource, 0.0))
			minutes = maxf(minutes, NEVER if gain <= 0.0 else missing / gain)
	return minutes
