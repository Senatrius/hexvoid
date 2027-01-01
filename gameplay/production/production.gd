class_name Production extends RefCounted
## Buildings that turn resources into others by a [RecipeDef]. In town they use the
## camp's stock, except for the [Reserves]. Outside of it they only use
## what was brought to them, and what they make waits for a carrier.
##
## A building can have several recipes to work on, its work list. It makes the first of
## them that has room and ingredients, and looks again after every batch.

signal produced(hex: Vector2i)
signal work_list_changed

const DONE := 1.0 - Stockpile.CLOSE_ENOUGH

var _buildings: Buildings
var _storage: CampStorage
var _stores: Stores
var _reserves: Reserves
var _speed: WorkSpeed
var _modifiers: Modifiers
var _discoveries: Discoveries
# Only for buildings where the player picked something other than the first recipe. Each
# holds recipes, the first choice first.
var _work_lists: Dictionary[Vector2i, Array] = {}
# What those buildings make at the moment.
var _current: Dictionary[Vector2i, RecipeDef] = {}
# Hexes in order of their turns at scarce ingredients: the one waiting longest
# comes first.
var _queue: Array[Vector2i] = []


func _init(buildings: Buildings, storage: CampStorage, stores: Stores, reserves: Reserves,
		speed: WorkSpeed, modifiers: Modifiers, discoveries: Discoveries) -> void:
	_buildings = buildings
	_storage = storage
	_stores = stores
	_reserves = reserves
	_speed = speed
	_modifiers = modifiers
	_discoveries = discoveries
	buildings.changed.connect(_update_queue)
	buildings.removed.connect(_on_building_removed)


## Buildings take turns when an ingredient is scarce, and what the one waiting
## longest is short of is kept for it. Otherwise those that need little at a time
## would always take it before the others have enough.
func tick(delta: float) -> void:
	var reserved := _reserves.get_all()
	for hex: Vector2i in _queue.duplicate():
		var building := _buildings.get_at(hex)
		_choose_recipe(building, reserved)
		if building.worker_count == 0:
			continue
		var recipe := get_recipe(building)
		var missing := _get_missing(building, recipe, reserved)
		if missing.is_empty():
			_advance(building, building.worker_count * delta * _speed.get_speed(building)
					/ recipe.seconds, reserved)
		elif building.is_in_town:
			for resource in missing:
				Amounts.add(reserved, resource, get_input(building, recipe)[resource])


func get_producers() -> Array[BuildingInstance]:
	var result: Array[BuildingInstance] = []
	for hex in _queue:
		result.append(_buildings.get_at(hex))
	return result


# --- Recipes ---

## What it makes at the moment.
func get_recipe(building: BuildingInstance) -> RecipeDef:
	return _current.get(building.position, building.definition.production.recipes[0])


## What it may make, the first choice first. Never empty.
func get_work_list(building: BuildingInstance) -> Array[RecipeDef]:
	if _work_lists.has(building.position):
		return _work_lists[building.position]
	return [building.definition.production.recipes[0]]


## What the player can pick from.
func get_recipes(building: BuildingInstance) -> Array[RecipeDef]:
	return building.definition.production.recipes.filter(_discoveries.allow)


## Only this one from now on.
func set_recipe(building: BuildingInstance, recipe: RecipeDef) -> bool:
	return set_work_list(building, [recipe])


func set_work_list(building: BuildingInstance, recipes: Array[RecipeDef]) -> bool:
	var possible := get_recipes(building)
	if recipes.is_empty() or recipes == get_work_list(building) \
			or not recipes.all(func(recipe: RecipeDef) -> bool: return possible.has(recipe)):
		return false
	_work_lists[building.position] = recipes.duplicate()
	if not recipes.has(get_recipe(building)):
		_switch_to(building, recipes[0])
	_current[building.position] = get_recipe(building)
	work_list_changed.emit()
	return true


## What any recipe on its work list uses.
func get_ingredients(building: BuildingInstance) -> Array[ResourceDef]:
	var ingredients: Array[ResourceDef] = []
	for recipe in get_work_list(building):
		for resource in recipe.input:
			if not ingredients.has(resource):
				ingredients.append(resource)
	return ingredients


## Whether something that lies in a building out of town belongs to the camp: what it
## made, and what it has no use for any more.
func is_for_camp(building: BuildingInstance, resource: ResourceDef) -> bool:
	if get_recipe(building).input.has(resource):
		return false
	var makes_it := get_work_list(building).any(func(recipe: RecipeDef) -> bool:
		return recipe.output.has(resource))
	return makes_it or not get_ingredients(building).has(resource)


## Whether there is room for one more batch.
func has_room_for(building: BuildingInstance, recipe: RecipeDef) -> bool:
	var batch := get_batch_of(building, recipe)
	for resource in batch:
		# A full camp has no use for what is made out of town either.
		var room := _storage.get_room(resource)
		if not building.is_in_town and room >= batch[resource]:
			room = _stores.get_capacity(building.position) \
					- _stores.get_amount(building.position, resource)
		if room < batch[resource]:
			return false
	return true


## What there isn't enough of for one batch, neither in the building nor at the camp.
func get_lacking(building: BuildingInstance, recipe: RecipeDef) -> Array[ResourceDef]:
	return _get_missing(building, recipe, _reserves.get_all(), true)


## What one batch makes in this building.
func get_batch(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	return get_batch_of(building, get_recipe(building))


## The same for a recipe that it may not make at the moment.
func get_batch_of(building: BuildingInstance,
		recipe: RecipeDef) -> Dictionary[ResourceDef, float]:
	return Amounts.times(recipe.output,
			building.definition.production.output_factor * _speed.get_output_factor(building))


## What one batch uses up in this building.
func get_input(building: BuildingInstance, recipe: RecipeDef) -> Dictionary[ResourceDef, float]:
	return _modifiers.save_fuel(recipe.input, building.definition, building.position)


# --- Working ---

## Whether everything for the next batch is there, and room for what it makes.
func can_make(building: BuildingInstance) -> bool:
	var recipe := get_recipe(building)
	return _get_missing(building, recipe, _reserves.get_all()).is_empty() \
			and has_room_for(building, recipe)


## One click does part of the next batch.
func click(building: BuildingInstance) -> bool:
	_choose_recipe(building, _reserves.get_all())
	if not can_make(building):
		return false
	_advance(building, _modifiers.get_factor(ModifierDef.Stat.CLICK_POWER, building.definition,
			building.position) / get_recipe(building).clicks, _reserves.get_all())
	return true


## As long as it never waits for ingredients.
func get_output_per_minute(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	return Amounts.times(get_batch(building), building.worker_count * 60.0
			* _speed.get_speed(building) / get_recipe(building).seconds)


## What that uses up.
func get_input_per_minute(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	return Amounts.times(get_input(building, get_recipe(building)), building.worker_count * 60.0
			* _speed.get_speed(building) / get_recipe(building).seconds)


# --- Saving ---

func to_save_data() -> Dictionary:
	var recipes := {}
	var current := {}
	for hex in _work_lists:
		recipes[hex] = _work_lists[hex].map(
				func(recipe: RecipeDef) -> String: return String(recipe.id))
		current[hex] = String(_current[hex].id)
	return {"recipes": recipes, "current": current, "queue": Array(_queue)}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for hex: Vector2i in data.recipes:
		var building := _buildings.get_at(hex)
		if building == null or building.definition.production == null:
			continue
		# Older saves have one recipe for each building.
		var ids: Array = data.recipes[hex] if data.recipes[hex] is Array \
				else [data.recipes[hex]]
		var recipes: Array[RecipeDef] = []
		for id: String in ids:
			var recipe: RecipeDef = catalog.recipes.get(StringName(id))
			if building.definition.production.recipes.has(recipe):
				recipes.append(recipe)
		if not recipes.is_empty():
			_work_lists[hex] = recipes
			var current: RecipeDef = catalog.recipes.get(
					StringName(data.get("current", {}).get(hex, ids[0])))
			_current[hex] = current if recipes.has(current) else recipes[0]
	_queue.assign(data.queue)
	_update_queue()


# --- Choosing from the work list ---

# A batch that was started is finished first, unless it can't go on.
func _choose_recipe(building: BuildingInstance,
		reserved: Dictionary[ResourceDef, float]) -> void:
	if get_work_list(building).size() == 1 or (building.progress > 0.0
			and _is_possible(building, get_recipe(building), reserved)):
		return
	var recipe := _find_possible(building, reserved)
	if recipe != null and recipe != get_recipe(building):
		_switch_to(building, recipe)


# Or null.
func _find_possible(building: BuildingInstance,
		reserved: Dictionary[ResourceDef, float]) -> RecipeDef:
	for recipe in get_work_list(building):
		if _is_possible(building, recipe, reserved):
			return recipe
	return null


func _is_possible(building: BuildingInstance, recipe: RecipeDef,
		reserved: Dictionary[ResourceDef, float]) -> bool:
	return has_room_for(building, recipe) \
			and _get_missing(building, recipe, reserved, true).is_empty()


# Half a tool doesn't turn into half a book.
func _switch_to(building: BuildingInstance, recipe: RecipeDef) -> void:
	_current[building.position] = recipe
	building.progress = 0.0


# --- Batches ---

# Out of town, [param counts_camp] also counts what a carrier could bring.
func _get_missing(building: BuildingInstance, recipe: RecipeDef,
		reserved: Dictionary[ResourceDef, float], counts_camp := false) -> Array[ResourceDef]:
	var missing: Array[ResourceDef] = []
	var input := get_input(building, recipe)
	for resource in input:
		var there := _stores.get_amount(building.position, resource)
		if building.is_in_town or counts_camp:
			there += maxf(_storage.get_amount(resource.id) - reserved.get(resource, 0.0), 0.0)
		if there < input[resource] - Stockpile.CLOSE_ENOUGH:
			missing.append(resource)
	return missing


# Work only moves forward while the ingredients for the next batch are there.
func _advance(building: BuildingInstance, batches: float,
		reserved: Dictionary[ResourceDef, float]) -> void:
	if not has_room_for(building, get_recipe(building)):
		return
	building.progress += batches
	while building.progress >= DONE and _can_go_on(building, reserved):
		building.progress = maxf(building.progress - 1.0, 0.0)
		_make_batch(building)
		_look_again(building, reserved)
	building.progress = minf(building.progress, 1.0)


func _can_go_on(building: BuildingInstance,
		reserved: Dictionary[ResourceDef, float]) -> bool:
	var recipe := get_recipe(building)
	return _get_missing(building, recipe, reserved).is_empty() \
			and has_room_for(building, recipe)


# After a batch. The time that is left over goes into the next one.
func _look_again(building: BuildingInstance,
		reserved: Dictionary[ResourceDef, float]) -> void:
	if get_work_list(building).size() == 1:
		return
	var before := get_recipe(building)
	var next := _find_possible(building, reserved)
	if next != null and next != before:
		var left := building.progress * before.seconds / next.seconds
		_switch_to(building, next)
		building.progress = left


func _make_batch(building: BuildingInstance) -> void:
	var hex := building.position
	var input := get_input(building, get_recipe(building))
	for resource in input:
		# What was brought here comes first.
		var from_store := Amounts.take(_stores.get_goods(hex), resource, input[resource])
		_storage.add(resource.id, from_store - input[resource])
	if building.is_in_town:
		_storage.store_all(get_batch(building))
	else:
		_stores.add(hex, get_batch(building))
	_queue.erase(hex)
	_queue.append(hex)
	produced.emit(hex)


func _update_queue() -> void:
	_queue = _queue.filter(_is_producer)
	for building in _buildings.get_all():
		if building.definition.production != null and not _queue.has(building.position):
			_queue.append(building.position)


func _is_producer(hex: Vector2i) -> bool:
	var building := _buildings.get_at(hex)
	return building != null and building.definition.production != null


func _on_building_removed(hex: Vector2i) -> void:
	_work_lists.erase(hex)
	_current.erase(hex)
	_queue.erase(hex)
