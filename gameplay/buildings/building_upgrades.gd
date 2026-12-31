class_name BuildingUpgrades extends RefCounted
## Levels of one single building, each making its workers a little faster. Now
## and then one is a milestone and adds to what they make. Paid with what the
## building itself makes, so buildings that are paid with the same goods form a group
## and can be improved together.
##
## Buildings that grow in place are different: a level is as good as one more of them,
## costs as much, and is always bought on its own.

## Buildings whose next level is paid with the same goods.
class Group:
	var resource: ResourceDef
	var buildings: Array[BuildingInstance] = []


## What improving a whole group would buy.
class GroupPlan:
	var levels: Dictionary[BuildingInstance, int] = {}
	var level_count := 0
	var cost: Dictionary[ResourceDef, float] = {}


# Goods that improving everything at once leaves alone.
var _kept: Dictionary[StringName, bool] = {}
var _buildings: Buildings
var _prices: Prices
var _storage: CampStorage
var _spending: Spending
var _goods: BuildingGoods
var _modifiers: Modifiers
var _rules: BuildingRules


func _init(buildings: Buildings, prices: Prices, storage: CampStorage, spending: Spending,
		goods: BuildingGoods, modifiers: Modifiers, rules: BuildingRules) -> void:
	_buildings = buildings
	_prices = prices
	_storage = storage
	_spending = spending
	_goods = goods
	_modifiers = modifiers
	_rules = rules
	for resource in rules.kept_at_first:
		_kept[resource.id] = true
	buildings.changed.connect(_raise_all)
	modifiers.changed.connect(_raise_all)


func can_have_levels(building: BuildingInstance) -> bool:
	return building.definition.grows_in_place or _pays_for_itself(building)


## The price of the level after [param level].
func get_cost(level: int, building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	if building.definition.grows_in_place:
		return _prices.get_growth_cost(building, level)
	if not _pays_for_itself(building):
		return {}
	return Amounts.rounded_up({_goods.get_main_product(building):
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
		_buildings.add_levels(building, bought.levels)
	return bought.levels


## Those that grow in place.
func get_growing() -> Array[BuildingInstance]:
	return _buildings.get_all().filter(func(building: BuildingInstance) -> bool:
		return building.definition.grows_in_place)


# --- Many at once ---

## Sorted by the name of what pays for them.
func get_groups(buildings: Array[BuildingInstance]) -> Array[Group]:
	var by_resource: Dictionary[ResourceDef, Group] = {}
	for building in buildings:
		if not _pays_for_itself(building):
			continue
		var resource := _goods.get_main_product(building)
		if not by_resource.has(resource):
			by_resource[resource] = Group.new()
			by_resource[resource].resource = resource
		by_resource[resource].buildings.append(building)
	var groups: Array[Group] = []
	groups.assign(by_resource.values())
	groups.sort_custom(func(a: Group, b: Group) -> bool:
		return a.resource.display_name < b.resource.display_name)
	return groups


## Always the cheapest level next, so the buildings that are behind catch up first.
## [param amount] counts for every single building, its share for the whole group.
func plan_group(group: Group, amount: BuyAmount) -> GroupPlan:
	var result := GroupPlan.new()
	while result.level_count < BuyAmount.MAX_LEVELS_AT_ONCE:
		var next: BuildingInstance
		var next_cost: Dictionary[ResourceDef, float] = {}
		for building in group.buildings:
			var planned: int = result.levels.get(building, 0)
			var level := building.level + planned
			if amount.max_levels > 0 and planned >= amount.max_levels \
					or building.definition.max_level > 0 \
					and level >= building.definition.max_level:
				continue
			var cost := get_cost(level, building)
			if next == null or Amounts.total(cost) < Amounts.total(next_cost):
				next = building
				next_cost = cost
		if next == null or not amount.fits(result.cost, next_cost, _storage):
			break
		Amounts.add_all(result.cost, next_cost)
		result.levels[next] = result.levels.get(next, 0) + 1
		result.level_count += 1
	return result


## Buys what [method plan_group] says and returns how many levels that were.
func buy_group(group: Group, amount: BuyAmount) -> int:
	var bought := plan_group(group, amount)
	for building in bought.levels:
		buy(building, BuyAmount.levels(bought.levels[building]))
	return bought.level_count


## Every group but the ones whose goods are kept.
func buy_all(buildings: Array[BuildingInstance], amount: BuyAmount) -> int:
	var count := 0
	for group in get_groups(buildings):
		if not is_kept(group.resource):
			count += buy_group(group, amount)
	return count


func is_kept(resource: ResourceDef) -> bool:
	return _kept.has(resource.id)


## Whether [method buy_all] should leave these goods for something else.
func set_kept(resource: ResourceDef, should_keep: bool) -> void:
	if should_keep:
		_kept[resource.id] = true
	else:
		_kept.erase(resource.id)


# Old and new buildings are never below the level that all start with. For a store
# that grows in place, levels are room and not skill, so it doesn't count.
func _raise_all() -> void:
	var least := roundi(_modifiers.get_sum(ModifierDef.Stat.START_LEVEL))
	if least <= 0:
		return
	for building in _buildings.get_all():
		if building.level < least and _pays_for_itself(building):
			_buildings.add_levels(building, least - building.level)


# Whether its levels are paid with what it makes.
func _pays_for_itself(building: BuildingInstance) -> bool:
	return building.definition.level_price > 0.0 and building.definition.has_workers()


func to_save_data() -> Dictionary:
	return {"kept": _kept.keys().map(func(id: StringName) -> String: return String(id))}


func load_save_data(data: Dictionary) -> void:
	if not data.has("kept"):
		return
	_kept.clear()
	for id: String in data.kept:
		_kept[StringName(id)] = true
