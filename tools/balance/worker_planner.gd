class_name WorkerPlanner extends RefCounted
## Spreads workers the way a sensible player does: food first, then whatever the
## next purchases are short of, down to the raw materials.

## Food for homes is kept this far above what they use.
const FOOD_MARGIN := 1.3
## Below this part of its cap, a stock is worth filling even without a plan for it.
const COMFORTABLE_FILL := 0.6
## Minutes of everything homes use that should be in stock.
const UPKEEP_MINUTES := 20.0
## A workshop is only staffed if its ingredients last this long.
const SUPPLY_MINUTES := 10.0
## Parts of a full store: enough to use up on something else, and enough to work with.
const PLENTY := 0.2
const ENOUGH_TO_GO_ON := 0.03

var _settlement: Settlement
var _food: ResourceDef


func _init(settlement: Settlement, food: ResourceDef) -> void:
	_settlement = settlement
	_food = food


## [param wishes] are what the player is saving for, the most urgent first.
func assign(wishes: Array[Wish], recipes: Array[RecipeDef]) -> void:
	var workplaces := _settlement.buildings.get_workplaces()
	for building in workplaces:
		building.worker_count = 0
	var missing := _get_missing(wishes, recipes)
	_pick_recipes(missing)
	_feed(workplaces)
	_supply_homes(workplaces)
	_staff_every_needed(workplaces, missing)
	# Workers go one by one to where the most work is left per worker there.
	while _settlement.workforce.get_idle_count() > 0:
		var best: BuildingInstance
		var most := 0.0
		for building in workplaces:
			var work := _get_minutes_of_work(building, missing) / (building.worker_count + 1)
			if work > most and not _is_full(building):
				best = building
				most = work
		if best == null:
			break
		best.add_worker()
	_use_the_rest(workplaces)


# Nobody leaves people standing around, least of all before a break. Workshops come
# first, because what they make is always short sooner or later.
func _use_the_rest(workplaces: Array[BuildingInstance]) -> void:
	var by_kind := workplaces.duplicate()
	by_kind.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
		return a.definition.production != null and b.definition.production == null)
	for building: BuildingInstance in by_kind:
		var has_room := _settlement.goods.get_products(building).any(
				func(resource: ResourceDef) -> bool:
					return _settlement.storage.get_room(resource) > 0.0)
		while has_room and not _is_full(building) and _settlement.workforce.get_idle_count() > 0:
			building.add_worker()


# Whether an ingredient is running out already.
func _is_using_up(building: BuildingInstance) -> bool:
	var income := Income.new(_settlement)
	var recipe := _settlement.production.get_recipe(building)
	var batches := (building.worker_count + 1) * SUPPLY_MINUTES * 60.0 / recipe.seconds \
			* _settlement.work_speed.get_speed(building)
	return recipe.input.keys().any(func(resource: ResourceDef) -> bool:
		return income.is_running_out(
				resource, _settlement.storage, recipe.input[resource] * batches))


# How much more of everything it takes, ingredients of ingredients included.
func _get_missing(wishes: Array[Wish],
		recipes: Array[RecipeDef]) -> Dictionary[ResourceDef, float]:
	var wanted: Dictionary[ResourceDef, float] = {}
	for i in wishes.size():
		# Anything new is wanted in full, however far off it is.
		var share := 1.0 if wishes[i].value >= SimulatedPlayer.NEW else 1.0 / (i + 1)
		Amounts.add_all(wanted, Amounts.times(wishes[i].cost, share))
	# Homes want more than grain, and a home that lacks something slows everyone.
	Amounts.add_all(wanted, Amounts.times(_settlement.upkeep.get_all_needs(), UPKEEP_MINUTES))
	for building in _settlement.buildings.get_workplaces():
		for resource in _settlement.goods.get_products(building):
			# Nobody fills a store with weapons.
			if resource.is_gear():
				continue
			Amounts.add(wanted, resource, COMFORTABLE_FILL * 0.1
					* _settlement.storage.get_capacity(resource))
	var missing: Dictionary[ResourceDef, float] = {}
	var open := wanted.duplicate()
	for depth in 4:
		var parts: Dictionary[ResourceDef, float] = {}
		for resource in open:
			var stock := _settlement.storage.get_amount(resource.id) if depth == 0 else \
					_settlement.storage.get_amount(resource.id) * 0.5
			var lack: float = maxf(open[resource] - stock, 0.0)
			if lack <= 0.0:
				continue
			Amounts.add(missing, resource, lack)
			# Where several recipes make the same, the first one is the simplest.
			for recipe in recipes:
				if recipe.output.has(resource):
					Amounts.add_all(parts, Amounts.times(recipe.input,
							lack / recipe.output[resource]))
					break
		open = parts
	return missing


func _pick_recipes(missing: Dictionary[ResourceDef, float]) -> void:
	for building in _settlement.buildings.get_all():
		if building.definition.production == null:
			continue
		var best := _settlement.production.get_recipe(building)
		for recipe in _settlement.production.get_recipes(building):
			if _settlement.storage.is_known(recipe.input) \
					and _get_need(recipe, missing) > _get_need(best, missing):
				best = recipe
		# What is made from that comes first, as long as there is enough to make it from.
		for recipe in _settlement.production.get_recipes(building):
			if _uses_product_of(recipe, best) and _is_missing(recipe, missing) \
					and _has_share_of_all(recipe, ENOUGH_TO_GO_ON):
				best = recipe
				break
		_settlement.production.set_recipe(building, best)


func _uses_product_of(recipe: RecipeDef, other: RecipeDef) -> bool:
	return recipe.input.keys().any(func(resource: ResourceDef) -> bool:
		return other.output.has(resource))


func _is_missing(recipe: RecipeDef, missing: Dictionary[ResourceDef, float]) -> bool:
	return recipe.output.keys().any(func(resource: ResourceDef) -> bool:
		return missing.get(resource, 0.0) > 0.0)


func _get_need(recipe: RecipeDef, missing: Dictionary[ResourceDef, float]) -> float:
	var need := 0.0
	for resource in recipe.output:
		need += missing.get(resource, 0.0)
		# Of two that make the same, the better one, as long as there is enough for it.
		if not resource.is_gear() and _has_share_of_all(recipe, PLENTY):
			need += recipe.output[resource]
	return need


# Whether every ingredient fills at least that part of its store.
func _has_share_of_all(recipe: RecipeDef, share: float) -> bool:
	return recipe.input.keys().all(func(resource: ResourceDef) -> bool:
		return _settlement.storage.get_amount(resource.id) \
				> share * _settlement.storage.get_capacity(resource))


func _feed(workplaces: Array[BuildingInstance]) -> void:
	var farms := workplaces.filter(func(building: BuildingInstance) -> bool:
		return _settlement.goods.get_products(building).has(_food))
	var needed: float = _settlement.upkeep.get_all_needs().get(_food, 0.0) * FOOD_MARGIN
	while _settlement.workforce.get_idle_count() > 0:
		var made := 0.0
		for farm: BuildingInstance in farms:
			made += Income.get_output(_settlement, farm).get(_food, 0.0)
		var free := farms.filter(func(farm: BuildingInstance) -> bool: return not _is_full(farm))
		if made >= needed or free.is_empty():
			return
		free[0].add_worker()


# The same for everything else homes use, such as bread and wood.
func _supply_homes(workplaces: Array[BuildingInstance]) -> void:
	var needs := _settlement.upkeep.get_all_needs()
	for resource in needs:
		if resource == _food:
			continue
		var made := 0.0
		for building in workplaces:
			made += Income.get_output(_settlement, building).get(resource, 0.0)
		for building in workplaces:
			var by_one: float = Income.get_output_of_one(_settlement, building).get(resource, 0.0)
			while by_one > 0.0 and made < needs[resource] * FOOD_MARGIN \
					and _settlement.workforce.get_idle_count() > 0 and not _is_full(building):
				building.add_worker()
				made += by_one


# One worker everywhere something is missing, the quickest jobs first. Without this,
# the big stocks such as grain would always look more urgent than a few tools.
func _staff_every_needed(workplaces: Array[BuildingInstance],
		missing: Dictionary[ResourceDef, float]) -> void:
	var needed: Array[BuildingInstance] = []
	var minutes: Dictionary[BuildingInstance, float] = {}
	for building in workplaces:
		minutes[building] = _get_minutes_of_work(building, missing)
		if minutes[building] > 0.0 and building.worker_count == 0 and not _is_full(building):
			needed.append(building)
	needed.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool:
		return minutes[a] < minutes[b])
	for building in needed:
		if _settlement.workforce.get_idle_count() > 0:
			building.add_worker()


func _get_minutes_of_work(building: BuildingInstance,
		missing: Dictionary[ResourceDef, float]) -> float:
	var output := Income.get_output_of_one(_settlement, building)
	var minutes := 0.0
	for resource in output:
		if output[resource] > 0.0 and _settlement.storage.get_room(resource) > 0.0:
			minutes = maxf(minutes, missing.get(resource, 0.0) / output[resource])
	return minutes


# More workers would only stand around: nothing left to gather or to work with, or
# the carrier can't take more.
func _is_full(building: BuildingInstance) -> bool:
	if building.definition.production != null:
		return building.worker_count >= 8 or _is_using_up(building)
	if building.definition.is_mine():
		return building.worker_count > 0 and Amounts.total(Income.get_output(
				_settlement, building)) >= _settlement.carriers.get_carried_per_minute(
				building.position)
	return building.worker_count >= _settlement.gathering.get_useful_worker_count(building)
