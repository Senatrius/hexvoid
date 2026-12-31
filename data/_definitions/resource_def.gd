class_name ResourceDef extends DataDef

enum Method {HARVEST, PRODUCE}
enum Tags {FARM, FOOD, CONSTRUCTION, PRODUCTION, WOOD, ORE, STONE, FUEL, PRECIOUS}

@export var gain_method := Method.HARVEST
## The camp's basic room for it, compared to the usual amount.
@export var storage_scale := 0.2
@export var tags: Array[Tags]
## Homes use this up before the other one, such as meat before grain.
@export var replaces: ResourceDef
## How much of the other one a single one of it stands for.
@export var replaces_amount := 1.0
## What one is worth in grain to travellers. 0 means it is worked out from the
## recipe that makes it.
@export var trade_value := 0.0

## For weapons: how many unarmed people one who carries it is worth in a fight.
@export_range(0.0, 100.0, 0.1) var arms_strength := 0.0
## For armour: how many unarmed people it adds to whoever wears it, with any weapon.
@export_range(0.0, 100.0, 0.1) var armour_strength := 0.0

@export_group("Deposits")
## Seconds one miner needs for one. 0 means it is never found in caves.
@export var dig_seconds := 0.0
## How likely a cave holds it, compared to the others.
@export var occurance := 1.0
## Every map has a cave with it.
@export var is_mandatory := false
## That cave is at most this many hexes from the camp. 0 means anywhere.
@export var max_camp_distance := 0


func is_deposit() -> bool:
	return dig_seconds > 0.0


func is_weapon() -> bool:
	return arms_strength > 0.0


func is_armour() -> bool:
	return armour_strength > 0.0


## What explorers take along and bring back.
func is_gear() -> bool:
	return is_weapon() or is_armour()


## Burnt in homes, so the cold raises how much of it they use.
func is_fuel() -> bool:
	return tags.has(Tags.WOOD) or tags.has(Tags.FUEL)


func is_food() -> bool:
	return tags.has(Tags.FOOD)


func is_ore() -> bool:
	return tags.has(Tags.ORE)


## Gold and the like.
func is_precious() -> bool:
	return tags.has(Tags.PRECIOUS)


## What bonuses for stores can be for: "food" is everything people eat.
func get_groups() -> Array[StringName]:
	var groups: Array[StringName] = [id]
	if is_food():
		groups.append(&"food")
	return groups
