class_name WorkSpeed extends RefCounted
## How fast the workers of one building work, everything included.

var _upkeep: Upkeep
var _modifiers: Modifiers
var _rules: BuildingRules


func _init(upkeep: Upkeep, modifiers: Modifiers, rules: BuildingRules) -> void:
	_upkeep = upkeep
	_modifiers = modifiers
	_rules = rules


## 1.0 is a worker without any help who lacks nothing.
func get_speed(building: BuildingInstance) -> float:
	return get_skill(building) * _upkeep.get_settlement_speed() \
			* _upkeep.get_workplace_speed(building)


## Without shortages: only upgrades and bonuses.
func get_skill(building: BuildingInstance) -> float:
	return (1.0 + building.level * _rules.speed_per_level) * _modifiers.get_factor(
			ModifierDef.Stat.WORK_SPEED, building.definition, building.position)
