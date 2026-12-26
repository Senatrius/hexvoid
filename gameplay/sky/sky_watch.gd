class_name SkyWatch extends RefCounted
## Eclipses, comets and falling stars, one at a time. They only happen while the
## game is played and someone watches the sky, and missing one costs nothing.
##
## The strongest building with [member BuildingDef.sky_power] decides how much they
## are worth: rewards are that many times bigger, and lasting events last that many
## times longer.
##
## The world is passed in and never kept, so the two don't keep each other alive.

signal started
signal collected(hex: Vector2i)

## Null most of the time.
var current: SkyEventDef
var seconds_left := 0.0
var seconds_to_next := 0.0
## Set of hexes where pieces of a shower lie.
var pieces: Dictionary[Vector2i, bool] = {}
var rng := RandomNumberGenerator.new()

var _events: Array[SkyEventDef] = []
var _rules: SkyRules
var _modifiers: Modifiers


func _init(catalog: Catalog, modifiers: Modifiers) -> void:
	rng.randomize()
	_events = catalog.sky_events.values()
	_rules = catalog.rules.sky
	_modifiers = modifiers
	seconds_to_next = _pick_seconds_between()


func tick(world: World, delta: float) -> void:
	if current != null:
		seconds_left -= delta
		if seconds_left <= 0.0:
			end()
		return
	if world.current == null or get_power(world.current) <= 0.0 or _events.is_empty():
		return
	seconds_to_next -= delta
	if seconds_to_next <= 0.0:
		var weights := PackedFloat32Array(_events.map(
				func(event: SkyEventDef) -> float: return event.weight))
		start(_events[rng.rand_weighted(weights)], world)


## How well a settlement watches the sky. 0.0 means not at all.
static func get_power(settlement: Settlement) -> float:
	var power := 0.0
	for building in settlement.buildings.get_all():
		power = maxf(power, building.definition.sky_power)
	return power


func start(event: SkyEventDef, world: World) -> void:
	end()
	current = event
	seconds_left = event.seconds
	match event.kind:
		SkyEventDef.Kind.LASTING:
			seconds_left *= maxf(get_power(world.current), 1.0)
			_modifiers.set_source(Modifiers.Source.SKY, event.id, event.modifiers)
		SkyEventDef.Kind.SHOWER:
			_drop_pieces(event.pieces, world)
	started.emit()


## Ends what is going on, if anything.
func end() -> void:
	if current == null:
		return
	if current.kind == SkyEventDef.Kind.LASTING:
		_modifiers.set_source(Modifiers.Source.SKY, current.id, [], 0)
	current = null
	pieces.clear()
	seconds_to_next = _pick_seconds_between()


## How far the event is, from 0.0 to 1.0.
func get_progress() -> float:
	return 0.0 if current == null else clampf(1.0 - seconds_left / current.seconds, 0.0, 1.0)


## Catches what crosses the map. Returns whether there was anything to catch.
func catch_star(world: World) -> bool:
	if current == null or current.kind != SkyEventDef.Kind.CATCH:
		return false
	world.current.storage.store_all(get_reward(current, world.current))
	end()
	return true


## Picks up a piece of a shower. The last one ends it.
func collect(hex: Vector2i, world: World) -> bool:
	if not pieces.erase(hex):
		return false
	world.current.storage.store_all(get_reward(current, world.current))
	collected.emit(hex)
	if pieces.is_empty():
		end()
	return true


## What one catch or one piece gives a settlement now.
func get_reward(event: SkyEventDef, settlement: Settlement) -> Dictionary[ResourceDef, float]:
	var reward: Dictionary[ResourceDef, float] = {}
	for resource in event.reward:
		reward[resource] = ceilf(event.reward[resource] * get_power(settlement)
				* settlement.storage.get_capacity(resource))
	return reward


## For time away: whatever was going on is over.
func pass_time() -> void:
	end()


func to_save_data() -> Dictionary:
	return {"seconds_to_next": seconds_to_next}


func load_save_data(data: Dictionary) -> void:
	seconds_to_next = data.get("seconds_to_next", seconds_to_next)


# Anywhere in sight, mountains included: they are only picked up, not built on.
func _drop_pieces(count: int, world: World) -> void:
	var camp := world.current.buildings.center
	var hexes := HexMath.hexes_in_range(camp, _rules.shower_distance).filter(
			func(hex: Vector2i) -> bool: return hex != camp and world.map.revealed.has(hex))
	while pieces.size() < count and not hexes.is_empty():
		pieces[hexes.pop_at(rng.randi_range(0, hexes.size() - 1))] = true


func _pick_seconds_between() -> float:
	return rng.randf_range(_rules.min_minutes, _rules.max_minutes) * 60.0
