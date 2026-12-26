class_name Scouting extends RefCounted
## Scouts who find out what a region holds. One party at a time; it takes food along,
## is gone for a while, also while the game is closed, and reports when it is back.
##
## The world is passed in and never kept, so the two don't keep each other alive.

signal left
signal returned(region: WorldRegion)

## Where they are going, or null while nobody is out.
var target: WorldRegion
var seconds_left := 0.0
var seconds_total := 0.0
## The regions they pass, their own first and the target last.
var way: Array[Vector2i] = []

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


func is_gate_open() -> bool:
	return is_map_known() and (_rules.gate == null or _projects.is_finished(_rules.gate))


func has_boats() -> bool:
	return _rules.boat_discovery != null and _discoveries.is_made(_rules.boat_discovery)


## The way to a region that can be scouted from [param from], or none.
func get_way(region: WorldRegion, from: Vector2i) -> Array[Vector2i]:
	if region.is_scouted or region.kind.is_sea():
		return []
	return _map.get_way(from, region.hex, has_boats())


## [param steps] is how many regions they travel one way.
func get_cost(steps: int) -> Dictionary[ResourceDef, float]:
	return Amounts.times(_rules.scout_cost, steps)


func get_seconds(steps: int) -> float:
	return steps * _rules.scout_minutes * 60.0 / (_rules.boat_speed if has_boats() else 1.0)


func can_send(region: WorldRegion, settlement: Settlement) -> bool:
	var steps := get_way(region, settlement.region).size() - 1
	return is_gate_open() and target == null and steps > 0 \
			and settlement.storage.can_pay(get_cost(steps))


func send(region: WorldRegion, settlement: Settlement) -> bool:
	if not can_send(region, settlement):
		return false
	way = get_way(region, settlement.region)
	settlement.storage.pay(get_cost(way.size() - 1))
	seconds_total = get_seconds(way.size() - 1)
	seconds_left = seconds_total
	target = region
	left.emit()
	return true


## How far they are, from 0.0 when they leave to 1.0 when they are back.
func get_progress() -> float:
	return 0.0 if target == null else clampf(1.0 - seconds_left / seconds_total, 0.0, 1.0)


## Also for time away.
func tick(world: World, delta: float) -> void:
	if target == null:
		return
	seconds_left -= delta
	if seconds_left > 0.0:
		return
	var region := target
	region.is_scouted = true
	var sent_from := world.get_settlement(way[0])
	if sent_from != null:
		sent_from.storage.store_all(_rules.scout_reward)
	target = null
	way = []
	returned.emit(region)


func to_save_data() -> Dictionary:
	if target == null:
		return {}
	return {"target": target.hex, "seconds_left": seconds_left, "seconds_total": seconds_total,
			"way": way}


func load_save_data(data: Dictionary) -> void:
	if data.is_empty() or _map.get_region(data.target) == null:
		return
	target = _map.get_region(data.target)
	seconds_left = data.seconds_left
	seconds_total = data.seconds_total
	way.assign(data.way)
