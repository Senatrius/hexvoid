class_name Research extends RefCounted
## Levels of research, for the whole world. The settlement that pays is passed in.

var _all: Array[ResearchDef] = []
var _levels: Dictionary[ResearchDef, int] = {}
var _modifiers: Modifiers
var _discoveries: Discoveries


func _init(all: Array[ResearchDef], modifiers: Modifiers, discoveries: Discoveries) -> void:
	_all = all
	_modifiers = modifiers
	_discoveries = discoveries


func get_all() -> Array[ResearchDef]:
	return _all


func get_level(research: ResearchDef) -> int:
	return _levels.get(research, 0)


## Known once a settlement has had what it costs.
func is_known(research: ResearchDef, storage: CampStorage) -> bool:
	return _discoveries.allow(research) and storage.is_known(research.cost)


func is_finished(research: ResearchDef) -> bool:
	return research.max_level > 0 and get_level(research) >= research.max_level


## The price of the level after [param level].
func get_cost(level: int, research: ResearchDef) -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(Amounts.times(research.cost, pow(research.cost_growth, level)))


func plan(research: ResearchDef, amount: BuyAmount, storage: CampStorage) -> BuyAmount.Plan:
	if not is_known(research, storage):
		return BuyAmount.Plan.new()
	return amount.plan(get_level(research), research.max_level, get_cost.bind(research), storage)


## Buys as many levels as [param amount] allows and returns how many.
func buy(research: ResearchDef, amount: BuyAmount, storage: CampStorage) -> int:
	var bought := plan(research, amount, storage)
	if bought.levels > 0:
		storage.pay(bought.cost)
		_set_level(research, get_level(research) + bought.levels)
	return bought.levels


func to_save_data() -> Dictionary:
	var data := {}
	for research in _levels:
		data[String(research.id)] = _levels[research]
	return data


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for id: String in data:
		var research: ResearchDef = catalog.research.get(StringName(id))
		if research != null:
			_set_level(research, int(data[id]))


func _set_level(research: ResearchDef, level: int) -> void:
	_levels[research] = level
	_modifiers.set_source(Modifiers.Source.RESEARCH, research.id, research.modifiers, level)
