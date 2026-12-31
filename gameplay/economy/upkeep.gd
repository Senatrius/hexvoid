class_name Upkeep extends RefCounted
## What buildings use up over time: food and fuel for homes, fuel for workplaces
## with someone in them and for whatever runs by itself. Takes it before anything is
## crafted, and remembers how well supplied everyone was. A shortage slows workers
## down but never stops them, and leaves no debt.

## Upkeep is taken in beats of this length.
const BEAT_SECONDS := 1.0
## How quickly work speed follows a shortage, so workers don't jump between slow
## and fast with every single delivery.
const ADAPT_SECONDS := 20.0

var _buildings: Buildings
var _storage: CampStorage
var _workforce: Workforce
var _heating: Heating
var _modifiers: Modifiers
var _rules: GameRules
# What can fill in for a resource, such as meat and bread for grain.
var _stand_ins: Dictionary[ResourceDef, Array] = {}
var _seconds_since_beat := 0.0
# The part of what was needed that was there lately, from 0.0 to 1.0.
var _shares: Dictionary[ResourceDef, float] = {}
# Asked for by every workplace in every tick, so only worked out again when
# something they depend on may have changed.
var _needs: Dictionary[ResourceDef, float] = {}
var _settlement_speed := 1.0
var _are_needs_old := true
var _is_speed_old := true


func _init(buildings: Buildings, storage: CampStorage, workforce: Workforce, heating: Heating,
		modifiers: Modifiers, catalog: Catalog) -> void:
	_buildings = buildings
	_storage = storage
	_workforce = workforce
	_heating = heating
	_modifiers = modifiers
	_rules = catalog.rules
	for resource: ResourceDef in catalog.resources.values():
		if resource.replaces != null:
			_stand_ins.get_or_add(resource.replaces, []).append(resource)
	buildings.changed.connect(_on_changed)
	modifiers.changed.connect(_on_changed)


func tick(delta: float) -> void:
	_seconds_since_beat += delta
	if _seconds_since_beat >= BEAT_SECONDS - Stockpile.CLOSE_ENOUGH:
		# Workers may have been moved, which decides what workplaces need.
		_are_needs_old = true
		consume(_seconds_since_beat)
		_seconds_since_beat = 0.0


## Takes what everything needs for [param seconds].
func consume(seconds: float) -> void:
	var needs := get_all_needs()
	for resource: ResourceDef in _shares.keys():
		if not needs.has(resource):
			_shares.erase(resource)
	for resource in needs:
		var needed := needs[resource] * seconds / 60.0
		if needed <= 0.0:
			continue
		var share := clampf(_take(resource, needed) / needed, 0.0, 1.0)
		_shares[resource] = lerpf(get_supply(resource), share,
				1.0 - exp(-seconds / ADAPT_SECONDS))
	_is_speed_old = true


# --- Needs per minute ---

## What one kind of building uses on a hex, or would use there.
func get_needs(definition: BuildingDef, hex: Vector2i) -> Dictionary[ResourceDef, float]:
	var needs: Dictionary[ResourceDef, float] = definition.upkeep.duplicate()
	if needs.is_empty():
		return needs
	if definition.housing == null:
		return _modifiers.save_fuel(needs, definition, hex)
	# Extra room raises the needs along with it.
	var room := float(_workforce.get_room(definition, hex)) / maxi(definition.pop_capacity, 1)
	var food := _modifiers.get_factor(ModifierDef.Stat.FOOD_NEEDS, definition, hex)
	var heating := _heating.get_factor(hex)
	for resource in needs:
		needs[resource] *= room * (food if resource.is_food() else 1.0) \
				* (heating if resource.is_fuel() else 1.0)
	return needs


func get_all_needs() -> Dictionary[ResourceDef, float]:
	if _are_needs_old:
		_are_needs_old = false
		_needs = {}
		for building in _buildings.get_all():
			if _uses_upkeep(building):
				Amounts.add_all(_needs, get_needs(building.definition, building.position))
	return _needs


## What crafts have to leave in stock for everything above.
func get_reserve() -> Dictionary[ResourceDef, float]:
	return Amounts.times(get_all_needs(), _rules.homes.reserve_minutes)


# --- How well that goes ---

func get_supply(resource: ResourceDef) -> float:
	return _shares.get(resource, 1.0)


## How well supplied a kind of building is, from 0.0 to 1.0. Everything it needs
## counts the same.
func get_share(definition: BuildingDef) -> float:
	if definition.upkeep.is_empty():
		return 1.0
	var total := 0.0
	for resource in definition.upkeep:
		total += get_supply(resource)
	return total / definition.upkeep.size()


## What can fill in for a resource.
func get_stand_ins(resource: ResourceDef) -> Array[ResourceDef]:
	var result: Array[ResourceDef] = []
	result.assign(_stand_ins.get(resource, []))
	return result


## What has been short lately.
func get_missing() -> Array[ResourceDef]:
	return _shares.keys().filter(
			func(resource: ResourceDef) -> bool: return get_supply(resource) < 0.95)


## The speed of all workers. Nobody lives in a particular home, so everyone shares
## the loss of a badly supplied one.
func get_settlement_speed() -> float:
	if _is_speed_old:
		_is_speed_old = false
		var badly_housed := 0.0
		for home in _buildings.get_homes():
			badly_housed += _workforce.get_room(home.definition, home.position) \
					* (1.0 - get_share(home.definition))
		_settlement_speed = 1.0 - _rules.workers.shortage_slowdown \
				* badly_housed / maxi(_workforce.get_housing(), 1)
	return _settlement_speed


## The speed of the workers in one workplace, by its own upkeep.
func get_workplace_speed(building: BuildingInstance) -> float:
	return 1.0 - _rules.workers.shortage_slowdown * (1.0 - get_share(building.definition))


func to_save_data() -> Dictionary:
	return {"seconds_since_beat": _seconds_since_beat, "shares": Amounts.to_save_data(_shares)}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	_seconds_since_beat = data.seconds_since_beat
	_shares = Amounts.from_save_data(data.shares, catalog)
	_on_changed()


func _on_changed() -> void:
	_are_needs_old = true
	_is_speed_old = true


func _uses_upkeep(building: BuildingInstance) -> bool:
	return building.worker_count > 0 or not building.definition.has_workers()


# Stand-ins are used along with the real thing, each by how much of it there is, so
# none runs out while there is plenty of the others.
func _take(resource: ResourceDef, needed: float) -> float:
	var stand_ins: Array = _stand_ins.get(resource, [])
	var there := _storage.get_amount(resource.id)
	for other: ResourceDef in stand_ins:
		there += _storage.get_amount(other.id) * other.replaces_amount
	var taken := minf(needed, there)
	if taken <= 0.0:
		return 0.0
	for used: ResourceDef in [resource] + stand_ins:
		var amount := _storage.get_amount(used.id)
		if amount > 0.0:
			_storage.add(used.id, -amount * taken / there)
	return taken
