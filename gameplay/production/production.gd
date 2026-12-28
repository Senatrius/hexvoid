class_name Production extends RefCounted
## Buildings that turn resources into others by a [RecipeDef]. In town they use the
## camp's stock and leave alone what upkeep needs soon. Outside of it they only use
## what was brought to them, and what they make waits for a carrier.

signal produced(hex: Vector2i)
signal recipe_changed

const DONE := 1.0 - Stockpile.CLOSE_ENOUGH

var _buildings: Buildings
var _storage: CampStorage
var _stores: Stores
var _upkeep: Upkeep
var _speed: WorkSpeed
var _modifiers: Modifiers
var _discoveries: Discoveries
# Only for buildings where the player picked something other than the first.
var _recipes: Dictionary[Vector2i, RecipeDef] = {}
# Hexes in order of their turns at scarce ingredients: the one waiting longest
# comes first.
var _queue: Array[Vector2i] = []


func _init(buildings: Buildings, storage: CampStorage, stores: Stores, upkeep: Upkeep,
		speed: WorkSpeed, modifiers: Modifiers, discoveries: Discoveries) -> void:
	_buildings = buildings
	_storage = storage
	_stores = stores
	_upkeep = upkeep
	_speed = speed
	_modifiers = modifiers
	_discoveries = discoveries
	buildings.changed.connect(_update_queue)
	buildings.removed.connect(_on_building_removed)


## Buildings take turns when an ingredient is scarce, and what the one waiting
## longest is short of is kept for it. Otherwise those that need little at a time
## would always take it before the others have enough.
func tick(delta: float) -> void:
	var reserved := _upkeep.get_reserve()
	for hex: Vector2i in _queue.duplicate():
		var building := _buildings.get_at(hex)
		if building.worker_count == 0:
			continue
		var recipe := get_recipe(building)
		var missing := _get_missing(building, reserved)
		if missing.is_empty():
			_advance(building, building.worker_count * delta * _speed.get_speed(building)
					/ recipe.seconds, reserved)
		elif building.is_in_town:
			for resource in missing:
				Amounts.add(reserved, resource, recipe.input[resource])


func get_producers() -> Array[BuildingInstance]:
	var result: Array[BuildingInstance] = []
	for hex in _queue:
		result.append(_buildings.get_at(hex))
	return result


# --- Recipes ---

func get_recipe(building: BuildingInstance) -> RecipeDef:
	return _recipes.get(building.position, building.definition.production.recipes[0])


## What the player can pick from.
func get_recipes(building: BuildingInstance) -> Array[RecipeDef]:
	return building.definition.production.recipes.filter(_discoveries.allow)


func set_recipe(building: BuildingInstance, recipe: RecipeDef) -> bool:
	if not get_recipes(building).has(recipe) or recipe == get_recipe(building):
		return false
	_recipes[building.position] = recipe
	# Half a tool doesn't turn into half a book.
	building.progress = 0.0
	recipe_changed.emit()
	return true


## What one batch makes in this building.
func get_batch(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	return Amounts.times(get_recipe(building).output,
			building.definition.production.output_factor * _speed.get_output_factor(building))


# --- Working ---

## Whether everything for the next batch is there, and room for what it makes.
func can_make(building: BuildingInstance) -> bool:
	return _get_missing(building, _upkeep.get_reserve()).is_empty() and _has_room(building)


## One click does part of the next batch.
func click(building: BuildingInstance) -> bool:
	if not can_make(building):
		return false
	_advance(building, _modifiers.get_factor(ModifierDef.Stat.CLICK_POWER, building.definition,
			building.position) / get_recipe(building).clicks, _upkeep.get_reserve())
	return true


## As long as it never waits for ingredients.
func get_output_per_minute(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	return Amounts.times(get_batch(building), building.worker_count * 60.0
			* _speed.get_speed(building) / get_recipe(building).seconds)


## What that uses up.
func get_input_per_minute(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	return Amounts.times(get_recipe(building).input, building.worker_count * 60.0
			* _speed.get_speed(building) / get_recipe(building).seconds)


# --- Saving ---

func to_save_data() -> Dictionary:
	var recipes := {}
	for hex in _recipes:
		recipes[hex] = String(_recipes[hex].id)
	return {"recipes": recipes, "queue": Array(_queue)}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for hex: Vector2i in data.recipes:
		var recipe: RecipeDef = catalog.recipes.get(StringName(data.recipes[hex]))
		var building := _buildings.get_at(hex)
		if recipe != null and building != null \
				and building.definition.production.recipes.has(recipe):
			_recipes[hex] = recipe
	_queue.assign(data.queue)
	_update_queue()


func _get_missing(building: BuildingInstance,
		reserved: Dictionary[ResourceDef, float]) -> Array[ResourceDef]:
	var missing: Array[ResourceDef] = []
	var input := get_recipe(building).input
	for resource in input:
		var there := _stores.get_amount(building.position, resource)
		if building.is_in_town:
			there += maxf(_storage.get_amount(resource.id) - reserved.get(resource, 0.0), 0.0)
		if there < input[resource] - Stockpile.CLOSE_ENOUGH:
			missing.append(resource)
	return missing


func _has_room(building: BuildingInstance) -> bool:
	var batch := get_batch(building)
	for resource in batch:
		var room := _storage.get_room(resource) if building.is_in_town \
				else _stores.get_capacity() - _stores.get_amount(building.position, resource)
		if room < batch[resource]:
			return false
	return true


# Work only moves forward while the ingredients for the next batch are there.
func _advance(building: BuildingInstance, batches: float,
		reserved: Dictionary[ResourceDef, float]) -> void:
	if not _has_room(building):
		return
	building.progress += batches
	while building.progress >= DONE and _get_missing(building, reserved).is_empty() \
			and _has_room(building):
		building.progress = maxf(building.progress - 1.0, 0.0)
		_make_batch(building)
	building.progress = minf(building.progress, 1.0)


func _make_batch(building: BuildingInstance) -> void:
	var hex := building.position
	var input := get_recipe(building).input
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
	_recipes.erase(hex)
	_queue.erase(hex)
