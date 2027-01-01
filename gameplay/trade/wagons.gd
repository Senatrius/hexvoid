class_name Wagons extends RefCounted
## The wagons of the whole world: how many there are, what the next one costs and how
## much fits on one.

## Those built for trade. Expeditions bring their own.
var count := 0
## How many of them [Megaprojects] need.
var supplying := 0

var _rules: TradeRules
var _modifiers: Modifiers


func _init(rules: TradeRules, modifiers: Modifiers) -> void:
	_rules = rules
	_modifiers = modifiers


## How much of something fits on one.
func get_load(resource: ResourceDef) -> float:
	return _rules.wagon_load * resource.storage_scale \
			* _modifiers.get_factor(ModifierDef.Stat.WAGON_LOAD)


func get_cost() -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(Amounts.times(
			_rules.wagon_cost, pow(_rules.wagon_cost_growth, count)))


func build(storage: CampStorage) -> bool:
	if not storage.pay(get_cost()):
		return false
	count += 1
	return true


func to_save_data() -> Dictionary:
	return {"count": count}


func load_save_data(data: Dictionary) -> void:
	count = int(data.get("count", 0))
