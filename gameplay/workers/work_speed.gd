class_name WorkSpeed extends RefCounted
## How fast the workers of one building work, everything included, and how much
## they get done each time.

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
	return _rules.get_speed_factor(building.level) * _modifiers.get_factor(
			ModifierDef.Stat.WORK_SPEED, building.definition, building.position)


## Times more that every harvest, piece or batch gives here.
func get_output_factor(building: BuildingInstance) -> float:
	return _rules.get_output_factor(building.level) * _modifiers.get_factor(
			ModifierDef.Stat.OUTPUT, building.definition, building.position)
