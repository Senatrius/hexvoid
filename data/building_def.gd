class_name BuildingDef extends DataDef

enum Placement {SETTLEMENT, ANY, DEPOSIT, FOREST, MOUNTAIN, WATER}

@export var tier := 0
@export var max_level := 0
@export var pop_capacity := 0
@export var cost: Dictionary[ResourceDef, float] = {}
@export var reveal_radius := 0
@export var placement_rules: Array[Placement] = []
@export var upkeep: Dictionary[ResourceDef, float] = {}
@export var tier_upgrade: BuildingDef
@export var cost_growth := 1.25

@export var housing: HousingSpec
@export var production: ProductionSpec
@export var gathering: GatheringSpec
@export var storage: StorageSpec

func receive_upkeep() -> Dictionary:
	var result := {}
	if food > 0.0:
		result[&"food"] = food
	if wood > 0.0:
		result[&"wood"] = wood
	result.merge(minerals)
	result.merge(products)
	return result
