class_name TradeRoutes extends RefCounted
## Trade between settlements. The player sets once what goes where, how full the
## stores there should be and how many wagons do it; the rest runs by itself, also
## while the game is closed.
##
## Wagons leave when enough is missing at the target to be worth the trip, and never
## take the last of anything.
##
## The world is passed in and never kept, so the two don't keep each other alive.

## A route was opened or closed.
signal changed

## What a route is doing, or why it isn't doing anything.
enum Status { GOING, RETURNING, NO_WAGONS, NO_WAY, FULL, SHORT, SHARED }

var routes: Array[TradeRoute] = []

var _map: WorldMap
var _rules: TradeRules
var _discoveries: Discoveries
var _wagons: Wagons
var _callings: Callings
var _ways: WagonWays


func _init(map: WorldMap, rules: TradeRules, discoveries: Discoveries,
		wagons: Wagons, callings: Callings, ways: WagonWays) -> void:
	_map = map
	_rules = rules
	_discoveries = discoveries
	_wagons = wagons
	_callings = callings
	_ways = ways


func is_known() -> bool:
	return _rules.trade_discovery != null and _discoveries.is_made(_rules.trade_discovery)


func get_routes_of(region: Vector2i) -> Array[TradeRoute]:
	return get_set_up().filter(
			func(route: TradeRoute) -> bool: return route.touches(region))


## Those of the player, without single trips along the road.
func get_set_up() -> Array[TradeRoute]:
	return routes.filter(func(route: TradeRoute) -> bool: return not route.is_automatic)


## Whether anything goes back and forth.
func is_running() -> bool:
	return routes.any(func(route: TradeRoute) -> bool:
		return route.wagons > 0 or route.journey != null)


# --- Setting up ---

## The same goods never go both ways, or wagons would only carry them around.
func can_open(from: Vector2i, to: Vector2i, resource: ResourceDef) -> bool:
	return is_known() and from != to and resource != null and _has_way(from, to) \
			and not get_set_up().any(func(route: TradeRoute) -> bool:
				return route.resource == resource and route.touches(from) and route.touches(to))


## Opens a route, with a wagon if one is free.
func open(from: Vector2i, to: Vector2i, resource: ResourceDef) -> bool:
	if not can_open(from, to, resource):
		return false
	var route := TradeRoute.new(from, to, resource)
	routes.append(route)
	add_wagon(route)
	changed.emit()
	return true


## Ends a route. What was on the way to the target goes back.
func close(route: TradeRoute, world: World) -> void:
	if not routes.has(route):
		return
	routes.erase(route)
	world.get_settlement(route.from).storage.unload(route.resource, route.cargo)
	changed.emit()


## A wagon that was taken off a route is only free once it is back. Those that trade
## along the road by themselves count as free: the player can have them at any time.
func get_free_wagons() -> int:
	var free := _wagons.count - _wagons.supplying
	for route in get_set_up():
		free -= maxi(route.wagons, route.wagons_out)
	return free


## Free ones that aren't out by themselves.
func get_idle_wagons() -> int:
	return get_free_wagons() - count_automatic()


func count_automatic() -> int:
	var count := 0
	for route in routes:
		if route.is_automatic:
			count += route.wagons_out
	return count


## One trip along the road with idle wagons, if it is worth it.
func send_once(from: Vector2i, to: Vector2i, resource: ResourceDef, world: World) -> bool:
	var route := TradeRoute.new(from, to, resource)
	route.is_automatic = true
	route.wagons = 1
	var amount := minf(_get_missing(route, world), _get_spare(route, world))
	route.wagons = clampi(ceili(amount / _get_whole_load(route)), 0, get_idle_wagons())
	if not _leave(route, world):
		return false
	routes.append(route)
	return true


func add_wagon(route: TradeRoute) -> bool:
	# One that is still out after it was taken off can be put back.
	if get_free_wagons() <= 0 and route.wagons >= route.wagons_out:
		return false
	route.wagons += 1
	return true


func remove_wagon(route: TradeRoute) -> bool:
	if route.wagons <= 0:
		return false
	route.wagons -= 1
	return true


# --- What it comes to ---

## One way.
func get_seconds(route: TradeRoute) -> float:
	return _ways.get_seconds(_get_way(route.from, route.to), _rules.minutes_per_region)


## The most its wagons can bring.
func get_most_per_minute(route: TradeRoute) -> float:
	return 0.0 if not _has_way(route.from, route.to) \
			else _get_whole_load(route) / (2.0 * get_seconds(route) / 60.0)


func get_status(route: TradeRoute, world: World) -> Status:
	if route.journey != null:
		return Status.RETURNING if route.is_returning else Status.GOING
	if _is_shared(route, world):
		return Status.SHARED
	if route.wagons == 0:
		return Status.NO_WAGONS
	if not _has_way(route.from, route.to):
		return Status.NO_WAY
	return Status.FULL if _get_missing(route, world) < _get_least_load(route, world) \
			else Status.SHORT


## Also for time away.
func tick(world: World, delta: float) -> void:
	for route in routes.duplicate():
		_tick_route(world, route, delta)
		if route.is_automatic and route.journey == null:
			routes.erase(route)


func to_save_data() -> Dictionary:
	return {"routes": routes.map(func(route: TradeRoute) -> Dictionary:
		return route.to_save_data())}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for saved: Dictionary in data.get("routes", []):
		var route := TradeRoute.from_save_data(saved, _map, catalog)
		if route != null:
			routes.append(route)


# Goes on until the time is used up, which can be several trips after a break.
func _tick_route(world: World, route: TradeRoute, delta: float) -> void:
	var left := delta
	while left > 0.0:
		if route.journey == null and not _leave(route, world):
			return
		var used := minf(left, route.journey.seconds_left)
		left -= used
		if not route.journey.tick(used):
			return
		_arrive(route, world)


func _leave(route: TradeRoute, world: World) -> bool:
	if route.wagons <= 0 or _is_shared(route, world):
		return false
	var amount := minf(minf(_get_whole_load(route), _get_missing(route, world)),
			_get_spare(route, world))
	if amount <= 0.0 or amount < _get_least_load(route, world):
		return false
	# Last, because looking for a way takes longest.
	var way := _get_way(route.from, route.to)
	if way.is_empty():
		return false
	world.get_settlement(route.from).storage.pay({route.resource: amount})
	route.cargo = amount
	route.wagons_out = route.wagons
	route.is_returning = false
	route.journey = Journey.new(way, get_seconds(route))
	return true


# What the target has no room for any more comes back.
func _arrive(route: TradeRoute, world: World) -> void:
	var here := world.get_settlement(route.from if route.is_returning else route.to)
	route.cargo -= here.storage.unload(route.resource, route.cargo)
	if route.is_returning:
		route.journey = null
		route.is_returning = false
		route.wagons_out = 0
		route.cargo = 0.0
		if route.is_automatic:
			route.wagons = 0
		return
	var way := route.journey.way.duplicate()
	way.reverse()
	route.journey = Journey.new(way, route.journey.seconds_total)
	route.is_returning = true


func _get_way(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	return _ways.get_way(from, to)


func _has_way(from: Vector2i, to: Vector2i) -> bool:
	return not _get_way(from, to).is_empty()


# Wagons would only carry goods from one stock to the same one.
static func _is_shared(route: TradeRoute, world: World) -> bool:
	var stores := world.get_settlement(route.from).storage.shared
	return stores != null and stores == world.get_settlement(route.to).storage.shared


func _get_whole_load(route: TradeRoute) -> float:
	return route.wagons * _wagons.get_load(route.resource) \
			* _callings.get_wagon_factor(route.from, route.to)


func _get_level(route: TradeRoute, world: World) -> float:
	return route.fill_share \
			* world.get_settlement(route.to).storage.get_capacity(route.resource)


# Counts what other routes are bringing already.
func _get_missing(route: TradeRoute, world: World) -> float:
	var missing := _get_level(route, world) \
			- world.get_settlement(route.to).storage.get_amount(route.resource.id)
	for other in routes:
		if other.to == route.to and other.resource == route.resource and not other.is_returning:
			missing -= other.cargo
	return maxf(missing, 0.0)


func _get_spare(route: TradeRoute, world: World) -> float:
	var storage := world.get_settlement(route.from).storage
	return storage.get_amount(route.resource.id) \
			- _rules.kept_share * storage.get_capacity(route.resource)


func _get_least_load(route: TradeRoute, world: World) -> float:
	return _rules.least_load * minf(_get_whole_load(route), _get_level(route, world))
