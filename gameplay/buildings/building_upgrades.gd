class_name BuildingUpgrades extends RefCounted
## Levels of one single building, each making its workers a little faster. Now
## and then one is a milestone and adds to what they make. Paid with what the
## building itself makes.

var _storage: CampStorage
var _spending: Spending
var _goods: BuildingGoods
var _rules: BuildingRules


func _init(storage: CampStorage, spending: Spending, goods: BuildingGoods,
		rules: BuildingRules) -> void:
	_storage = storage
	_spending = spending
	_goods = goods
	_rules = rules


func can_have_levels(building: BuildingInstance) -> bool:
	return building.definition.level_price > 0.0 and building.definition.has_workers()


## The price of the level after [param level].
func get_cost(level: int, building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	if not can_have_levels(building):
		return {}
	return Amounts.rounded_up({_goods.get_products(building)[0]:
			building.definition.level_price * pow(_rules.level_cost_growth, level)})


func plan(building: BuildingInstance, amount: BuyAmount) -> BuyAmount.Plan:
	return amount.plan(building.level, building.definition.max_level, get_cost.bind(building),
			_storage)


## Buys as many levels as [param amount] allows and returns how many.
func buy(building: BuildingInstance, amount: BuyAmount) -> int:
	var bought := plan(building, amount)
	if bought.levels > 0:
		_storage.pay(bought.cost)
		_spending.remember(building.position, bought.cost)
		building.level += bought.levels
	return bought.levels
