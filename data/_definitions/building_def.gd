class_name BuildingDef extends DataDef

## Where a building can stand. One rule that fits is enough.
enum Placement {
	SETTLEMENT, ## Touching the camp or the town around it. Trees are cleared.
	ANY, ## Any open land.
	DEPOSIT, ## An explored cave.
	FOREST, ## A forest, which is cleared.
	MOUNTAIN, ## A mountain without a cave.
	SHORE, ## Open land next to a river or lake.
}

@export var tier := 0
## Upgrade levels it can get. 0 means there is no last one.
@export var max_level := 0
@export var pop_capacity := 0
@export var reveal_radius := 0
## Empty for what stands from the start and can only be rebuilt.
@export var placement_rules: Array[Placement] = []
## Made per minute all by itself, without any workers.
@export var income: Dictionary[ResourceDef, float] = {}
## Times more that each click on the land around does, once this stands. Only the
## best one counts.
@export var click_strength := 1.0
## How well it watches the sky: with 2.0, what happens there is worth twice as much
## as with 1.0. Without any, nothing is seen. Only the best one counts.
@export var sky_power := 0.0
## Travellers who can stay here at the same time. Without any, none come.
@export var stalls := 0
## Used up per minute: always in homes, elsewhere only while someone works there.
@export var upkeep: Dictionary[ResourceDef, float] = {}
## Share less fuel that homes next to it burn.
@export var warmth := 0.0
## What it can be rebuilt into. It can only be built that way.
@export var tier_upgrade: BuildingDef
## This one has to stand in the settlement first. Empty means none.
@export var built_after: BuildingDef

@export_group("Cost")
@export var cost: Dictionary[ResourceDef, float] = {}
@export var cost_growth := 1.25
## What the very first one costs instead. Empty means the same as the others.
## The growth then starts with the second.
@export var first_cost: Dictionary[ResourceDef, float] = {}
## More kinds of things that only later ones need.
@export var later_costs: Array[LaterCost] = []
## Price of the first upgrade level, paid with what the building itself makes.
## 0 means it can't be upgraded.
@export var level_price := 0.0

@export_group("What it does")
@export var housing: HousingSpec
@export var production: ProductionSpec
@export var gathering: GatheringSpec
@export var storage: StorageSpec


func get_groups() -> Array[StringName]:
	var groups: Array[StringName] = [id]
	if housing != null:
		groups.append(&"home")
	if gathering != null:
		groups.append(&"gathering")
	if production != null:
		groups.append(&"production")
	return groups


func has_workers() -> bool:
	return gathering != null or production != null


func is_mine() -> bool:
	return gathering != null and gathering.digs_deposit


## Whether this is [param other], or can be rebuilt into it sooner or later.
func leads_to(other: BuildingDef) -> bool:
	var step := self
	while step != null:
		if step == other:
			return true
		step = step.tier_upgrade
	return false
