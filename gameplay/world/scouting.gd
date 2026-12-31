class_name Scouting extends RefCounted
## Scouts who find out what far regions hold, and all they pass on the way. One party
## at a time; it takes food along, is gone for a while, also while the game is closed,
## and reports when it is back.
##
## The world is passed in and never kept, so the two don't keep each other alive.

signal left
## [param count] is how much land they scouted.
signal returned(region: WorldRegion, count: int)

const ANYWHERE := 1000000

## Where they are going, or null while nobody is out.
var target: WorldRegion
## There and back.
var journey: Journey

var _map: WorldMap
var _rules: WorldRules
var _discoveries: Discoveries
var _projects: Projects


func _init(map: WorldMap, rules: WorldRules, discoveries: Discoveries,
		projects: Projects) -> void:
	_map = map
	_rules = rules
	_discoveries = discoveries
	_projects = projects


## Whether the player can look at the map of the world.
func is_map_known() -> bool:
	return not _map.regions.is_empty() and _discoveries.is_made(_rules.map_discovery)


## Whether anyone but scouts can leave.
func is_gate_open() -> bool:
	return is_map_known() and (_rules.gate == null or _projects.is_finished(_rules.gate))


## How many regions far scouts can go now. The gate lets them out before it is finished.
func get_reach() -> int:
	if is_gate_open():
		return ANYWHERE
	var stages := _projects.get_finished_stages(_rules.gate) if is_map_known() else 0
	if stages == 0:
		return 0
	return ANYWHERE if stages > _rules.scouting_distances.size() \
			else _rules.scouting_distances[stages - 1]


func has_boats() -> bool:
	return _rules.boat_discovery != null and _discoveries.is_made(_rules.boat_discovery)


## The way to a region that can be scouted from [param from], or none.
func get_way(region: WorldRegion, from: Vector2i) -> Array[Vector2i]:
	if region.is_scouted or region.kind.is_sea():
		return []
	return _map.get_way(from, region.hex, has_boats(), true)


## Every region that scouts from [param from] can go to, with how many steps it is.
func get_targets(from: Vector2i) -> Dictionary[Vector2i, int]:
	var distances := _map.get_distances(from, has_boats(), true)
	for hex: Vector2i in distances.keys():
		var region := _map.get_region(hex)
		if region.is_scouted or not region.is_seen or region.kind.is_sea() \
				or distances[hex] > get_reach():
			distances.erase(hex)
	return distances


## [param steps] is how many regions they travel one way.
func get_cost(steps: int) -> Dictionary[ResourceDef, float]:
	return Amounts.times(_rules.scout_cost, steps)


func get_seconds(steps: int) -> float:
	return steps * _rules.scout_minutes * 60.0 / get_speed()


## How fast people travel through the world, compared to going on foot.
func get_speed() -> float:
	return _rules.boat_speed if has_boats() else 1.0


func can_send(region: WorldRegion, settlement: Settlement) -> bool:
	if target != null:
		return false
	var steps := get_way(region, settlement.region).size() - 1
	return steps > 0 and steps <= get_reach() \
			and settlement.storage.can_pay(get_cost(steps))


func send(region: WorldRegion, settlement: Settlement) -> bool:
	if not can_send(region, settlement):
		return false
	var way := get_way(region, settlement.region)
	settlement.storage.pay(get_cost(way.size() - 1))
	journey = Journey.new(way, get_seconds(way.size() - 1))
	target = region
	left.emit()
	return true


## Also for time away.
func tick(world: World, delta: float) -> void:
	if journey == null or not journey.tick(delta):
		return
	var region := target
	var count := 0
	for hex in journey.way:
		count += _map.scout_around(hex, _rules.scouted_around_target if hex == region.hex
				else _rules.scouted_along_way, _rules.sight)
	var sent_from := world.get_settlement(journey.get_start())
	if sent_from != null:
		sent_from.storage.store_all(Amounts.times(_rules.scout_reward, count))
	target = null
	journey = null
	returned.emit(region, count)


func to_save_data() -> Dictionary:
	return {} if journey == null else journey.to_save_data()


func load_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	journey = Journey.from_save_data(data, _map)
	if journey != null:
		target = _map.get_region(journey.get_target())
