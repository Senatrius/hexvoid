class_name Outposts extends RefCounted
## Camps in other regions. Each gathers one thing all the time and has a wagon that
## takes it home, also while the game is closed. The further away, the less arrives.
##
## The world is passed in and never kept, so the two don't keep each other alive.

## One was begun, finished or improved.
signal changed

## Why no outpost can be built in a region.
enum Obstacle {
	NONE,
	UNKNOWN_LAND, ## Nobody has scouted it.
	NOTHING_TO_GATHER,
	TAKEN, ## Somebody lives there already.
	GUARDED,
	NO_WAY,
	NOT_LEARNT, ## Something is there, but nobody knows what to do with it.
}

var all: Array[Outpost] = []

var _map: WorldMap
var _rules: OutpostRules
var _discoveries: Discoveries
var _scouting: Scouting
var _modifiers: Modifiers
var _callings: Callings
# What can be built where. No kind of region has two.
var _kinds: Dictionary[RegionDef, OutpostDef] = {}


func _init(map: WorldMap, rules: OutpostRules, discoveries: Discoveries, scouting: Scouting,
		modifiers: Modifiers, callings: Callings, kinds: Array) -> void:
	_map = map
	_rules = rules
	_discoveries = discoveries
	_scouting = scouting
	_modifiers = modifiers
	_callings = callings
	for kind: OutpostDef in kinds:
		for region in kind.regions:
			_kinds[region] = kind


func is_known() -> bool:
	return _rules.discovery != null and _discoveries.is_made(_rules.discovery)


## The one in a region, finished or not, or null.
func get_at(hex: Vector2i) -> Outpost:
	for outpost in all:
		if outpost.hex == hex:
			return outpost
	return null


## Those where travellers can rest.
func get_built() -> Array[Outpost]:
	return all.filter(func(outpost: Outpost) -> bool: return outpost.is_built)


# --- Building ---

## What could stand in a region of this kind, or null.
func get_kind(region: WorldRegion) -> OutpostDef:
	var kind: OutpostDef = _kinds.get(region.kind)
	return null if kind == null or (kind.only_by_sea and not _map.is_by_sea(region.hex)) else kind


func get_cost(definition: OutpostDef) -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(Amounts.times(
			definition.cost, pow(_rules.cost_growth, all.size())))


func get_obstacle(region: WorldRegion, world: World) -> Obstacle:
	if not region.is_scouted:
		return Obstacle.UNKNOWN_LAND
	if _map.built_over.has(region.hex) or get_at(region.hex) != null \
			or world.get_settlement(region.hex) != null \
			or world.expeditions.is_heading_for(region.hex):
		return Obstacle.TAKEN
	if get_kind(region) == null:
		return Obstacle.NOTHING_TO_GATHER
	if not _discoveries.allow(get_kind(region)):
		return Obstacle.NOT_LEARNT
	if region.guard != null:
		return Obstacle.GUARDED
	return Obstacle.NONE if _has_way(world.current.region, region.hex) else Obstacle.NO_WAY


func can_build(region: WorldRegion, world: World) -> bool:
	if not is_known() or get_obstacle(region, world) != Obstacle.NONE:
		return false
	var definition := get_kind(region)
	return world.current.workforce.get_idle_count() >= definition.workers \
			and world.current.storage.can_pay(get_cost(definition))


## Sends builders from the settlement the player looks at.
func build(region: WorldRegion, world: World) -> bool:
	if not can_build(region, world):
		return false
	var definition := get_kind(region)
	world.current.storage.pay(get_cost(definition))
	world.current.workforce.leave(definition.workers)
	var outpost := Outpost.new()
	outpost.definition = definition
	outpost.hex = region.hex
	outpost.home = world.current.region
	outpost.journey = _make_journey(outpost.home, outpost.hex)
	all.append(outpost)
	changed.emit()
	return true


func get_improve_cost(outpost: Outpost) -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(Amounts.times(
			outpost.definition.improve_cost, pow(_rules.improve_growth, outpost.level)))


func can_improve(outpost: Outpost, storage: CampStorage) -> bool:
	return outpost.is_built and storage.can_pay(get_improve_cost(outpost))


func improve(outpost: Outpost, storage: CampStorage) -> bool:
	if not can_improve(outpost, storage):
		return false
	storage.pay(get_improve_cost(outpost))
	outpost.level += 1
	changed.emit()
	return true


## Whether an outpost could send everything to [param region] instead.
func can_redirect(outpost: Outpost, region: Vector2i) -> bool:
	return outpost.is_built and outpost.home != region and _has_way(outpost.hex, region)


## From now on everything goes there. A wagon that is on its way home turns around.
func redirect(outpost: Outpost, region: Vector2i) -> bool:
	if not can_redirect(outpost, region):
		return false
	outpost.home = region
	if outpost.is_homeward:
		outpost.journey = _make_journey(outpost.hex, region)
	changed.emit()
	return true


# --- What it comes to ---

func get_gathered_per_minute(outpost: Outpost) -> float:
	return outpost.definition.per_minute * _rules.get_improvement(outpost.level) \
			* _callings.get_outpost_factor(outpost.home, outpost.definition)


func get_load(outpost: Outpost) -> float:
	return _get_load(outpost.definition, outpost.level, outpost.home)


## What arrives at home in the long run. A long way limits it to what the wagon takes.
func get_delivered_per_minute(outpost: Outpost) -> float:
	return minf(get_gathered_per_minute(outpost),
			get_load(outpost) / _get_round_trip_minutes(outpost.home, outpost.hex))


## The same for one that isn't built yet.
func get_expected_per_minute(region: WorldRegion, from: Vector2i) -> float:
	var definition := get_kind(region)
	return minf(definition.per_minute * _callings.get_outpost_factor(from, definition),
			_get_load(definition, 0, from) / _get_round_trip_minutes(from, region.hex))


## Also for time away.
func tick(world: World, delta: float) -> void:
	for outpost in all:
		_tick_one(outpost, world, delta)


func to_save_data() -> Dictionary:
	return {"all": all.map(func(outpost: Outpost) -> Dictionary:
		return outpost.to_save_data())}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for saved: Dictionary in data.get("all", []):
		var outpost := Outpost.from_save_data(saved, _map, catalog)
		if outpost != null and _map.get_region(outpost.hex) != null:
			all.append(outpost)


func _tick_one(outpost: Outpost, world: World, delta: float) -> void:
	var time := delta
	while time > 0.0:
		if outpost.journey == null:
			time -= _wait_for_load(outpost, time)
			continue
		var used := minf(time, outpost.journey.seconds_left)
		_gather(outpost, used)
		time -= used
		if outpost.journey.tick(used):
			_arrive(outpost, world)


# Gathers until a trip is worth it, and sends the wagon then. Returns how long it took.
func _wait_for_load(outpost: Outpost, time: float) -> float:
	var missing := get_load(outpost) * _rules.least_load - outpost.waiting
	var needed := maxf(missing, 0.0) / get_gathered_per_minute(outpost) * 60.0
	if needed > time:
		_gather(outpost, time)
		return time
	_gather(outpost, needed)
	outpost.cargo = minf(outpost.waiting, get_load(outpost))
	outpost.waiting -= outpost.cargo
	outpost.is_homeward = true
	outpost.journey = _make_journey(outpost.hex, outpost.home)
	return needed


func _gather(outpost: Outpost, seconds: float) -> void:
	if outpost.is_built:
		outpost.waiting = minf(outpost.waiting + get_gathered_per_minute(outpost) * seconds / 60.0,
				maxf(get_load(outpost) * _rules.most_loads, outpost.waiting))


func _arrive(outpost: Outpost, world: World) -> void:
	outpost.journey = null
	if not outpost.is_built:
		outpost.is_built = true
		changed.emit()
	elif outpost.is_homeward:
		world.get_settlement(outpost.home).storage.unload(
				outpost.definition.gathers, outpost.cargo)
		outpost.cargo = 0.0
		outpost.is_homeward = false
		outpost.journey = _make_journey(outpost.home, outpost.hex)


func _get_load(definition: OutpostDef, level: int, home: Vector2i) -> float:
	return _rules.wagon_load * definition.gathers.storage_scale * _rules.get_improvement(level) \
			* _modifiers.get_factor(ModifierDef.Stat.WAGON_LOAD) \
			* _callings.get_outpost_factor(home, definition)


func _has_way(from: Vector2i, to: Vector2i) -> bool:
	return not _map.get_way(from, to, _scouting.has_boats()).is_empty()


func _make_journey(from: Vector2i, to: Vector2i) -> Journey:
	var way := _map.get_way(from, to, _scouting.has_boats())
	return Journey.new(way, _get_seconds(way.size() - 1))


func _get_round_trip_minutes(home: Vector2i, hex: Vector2i) -> float:
	var steps := _map.get_way(home, hex, _scouting.has_boats()).size() - 1
	return 2.0 * _get_seconds(steps) / 60.0


func _get_seconds(steps: int) -> float:
	return steps * _rules.minutes_per_region * 60.0 / _scouting.get_speed()
