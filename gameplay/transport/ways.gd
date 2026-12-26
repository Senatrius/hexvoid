class_name Ways extends RefCounted
## Where carriers walk: from every building outside the town to the camp, and to
## the building it supplies if the player switched that on. Ways prefer roads, so
## they merge on their own.

## One end to the other, both hexes included.
class Way:
	var hexes: Array[Vector2i] = []
	var seconds := INF

	func exists() -> bool:
		return not hexes.is_empty()

const NOWHERE := RegionMap.NOWHERE

var _map: RegionMap
var _buildings: Buildings
var _land: Land
var _roads: Roads
var _modifiers: Modifiers
var _goods: BuildingGoods
var _rules: TransportRules
# Set of buildings that send their goods to production instead of the camp.
var _to_production: Dictionary[Vector2i, bool] = {}
var _to_camp: Dictionary[Vector2i, Way] = {}
var _to_target: Dictionary[Vector2i, Way] = {}
var _targets: Dictionary[Vector2i, Vector2i] = {}
var _are_old := true


func _init(map: RegionMap, buildings: Buildings, land: Land, roads: Roads,
		modifiers: Modifiers, goods: BuildingGoods, rules: TransportRules) -> void:
	_map = map
	_buildings = buildings
	_land = land
	_roads = roads
	_modifiers = modifiers
	_rules = rules
	_goods = goods
	buildings.changed.connect(forget)
	buildings.removed.connect(_on_building_removed)
	land.changed.connect(forget)
	roads.changed.connect(forget)
	modifiers.changed.connect(forget)


## Has all ways found again when they are needed next.
func forget() -> void:
	_are_old = true


func get_way_to_camp(hex: Vector2i) -> Way:
	_find_all()
	return _to_camp.get(hex, Way.new())


func get_way_to_target(hex: Vector2i) -> Way:
	_find_all()
	return _to_target.get(hex, Way.new())


## The building that [param hex] supplies, or NOWHERE if it sends to the camp.
func get_target(hex: Vector2i) -> Vector2i:
	_find_all()
	return _targets.get(hex, NOWHERE)


## Whether a hex shows as the end of a road.
func is_road_end(hex: Vector2i) -> bool:
	var building := _buildings.get_at(hex)
	return _buildings.is_town(hex) or (building != null and building.needs_carrier())


## Whether carriers cross water without getting wet.
func has_bridges() -> bool:
	return _modifiers.get_factor(ModifierDef.Stat.WATER_SPEED) > 1.0


# --- Supply routes ---

func sends_to_production(hex: Vector2i) -> bool:
	return _to_production.has(hex)


func set_sends_to_production(hex: Vector2i, is_on: bool) -> void:
	if is_on:
		_to_production[hex] = true
	else:
		_to_production.erase(hex)
	forget()


## Only what gathers can choose where to send.
func can_send_to_production(building: BuildingInstance) -> bool:
	return building != null and building.definition.gathering != null


## Buildings within reach that make something [param user] uses and don't send to
## production yet.
func get_possible_suppliers(user: BuildingInstance) -> Array[BuildingInstance]:
	return _buildings.get_all().filter(func(building: BuildingInstance) -> bool:
		return can_send_to_production(building) and not sends_to_production(building.position) \
				and HexMath.distance(building.position, user.position) <= _rules.route_reach \
				and _can_supply(building, user))


func get_suppliers(user: BuildingInstance) -> Array[BuildingInstance]:
	return _buildings.get_all().filter(func(building: BuildingInstance) -> bool:
		return get_target(building.position) == user.position)


func to_save_data() -> Dictionary:
	return {"to_production": _to_production.keys()}


func load_save_data(data: Dictionary) -> void:
	for hex: Vector2i in data.to_production:
		_to_production[hex] = true
	forget()


# --- Finding ways ---

func _find_all() -> void:
	if not _are_old:
		return
	_are_old = false
	_to_camp.clear()
	_to_target.clear()
	_targets.clear()
	for building in _buildings.get_all():
		if building.needs_carrier():
			var hex := building.position
			_to_camp[hex] = _find_way(hex, _buildings.center)
			if sends_to_production(hex):
				_find_target(building)


# The nearest building that uses the goods, by how long the walk takes.
func _find_target(building: BuildingInstance) -> void:
	var hex := building.position
	var shortest := INF
	for user in _buildings.get_all():
		if not _can_supply(building, user):
			continue
		var way := _find_way(hex, user.position)
		if way.exists() and way.seconds < shortest:
			shortest = way.seconds
			_to_target[hex] = way
			_targets[hex] = user.position


func _can_supply(building: BuildingInstance, user: BuildingInstance) -> bool:
	var used := _goods.get_ingredients(user)
	return _goods.get_products(building).any(
			func(resource: ResourceDef) -> bool: return used.has(resource))


# A* over the hexes. Empty if there is no way.
func _find_way(from: Vector2i, to: Vector2i) -> Way:
	var way := Way.new()
	var open: Dictionary[Vector2i, float] = {from: 0.0}
	var came_from: Dictionary[Vector2i, Vector2i] = {}
	var costs: Dictionary[Vector2i, float] = {from: 0.0}
	var cheapest_step := 1.0 / _get_road_speed()
	while not open.is_empty():
		var current := _get_cheapest(open)
		open.erase(current)
		if current == to:
			way.hexes = _walk_back(came_from, from, to)
			way.seconds = costs[to] / _get_hexes_per_second()
			return way
		for near in HexMath.neighbors(current):
			var cost := costs[current] + _get_step_cost(near, to)
			if cost < costs.get(near, INF):
				costs[near] = cost
				came_from[near] = current
				open[near] = cost + HexMath.distance(near, to) * cheapest_step
	return way


static func _get_cheapest(open: Dictionary[Vector2i, float]) -> Vector2i:
	var cheapest: Vector2i = open.keys()[0]
	for hex in open:
		if open[hex] < open[cheapest]:
			cheapest = hex
	return cheapest


static func _walk_back(came_from: Dictionary[Vector2i, Vector2i], from: Vector2i,
		to: Vector2i) -> Array[Vector2i]:
	var hexes: Array[Vector2i] = [to]
	while hexes.back() != from:
		hexes.append(came_from[hexes.back()])
	hexes.reverse()
	return hexes


func _get_road_speed() -> float:
	return _rules.road_speed * _modifiers.get_factor(ModifierDef.Stat.ROAD_SPEED)


func _get_hexes_per_second() -> float:
	return _rules.carrier_speed * _modifiers.get_factor(ModifierDef.Stat.CARRIER_SPEED)


# Roads are cheap to walk, fields and forests dear, water dearer, and only the town
# lets carriers pass through its buildings. INF where nothing can walk.
func _get_step_cost(hex: Vector2i, goal: Vector2i) -> float:
	# The town is paved already.
	if _buildings.is_town(hex):
		return 1.0 / _get_road_speed()
	if hex == goal:
		return 1.0
	if _map.is_open_water(hex):
		return maxf(1.0 / _get_road_speed(), _rules.wading_step_cost
				/ _modifiers.get_factor(ModifierDef.Stat.WATER_SPEED))
	if not _map.terrain.has_hex(hex) or _map.terrain.mountains.has(hex) \
			or _is_blocked(hex) or _map.project_hexes.has(hex):
		return INF
	if _roads.roads.has(hex):
		return 1.0 / _get_road_speed()
	if _land.has_forest(hex) or _land.get_planted(hex) != null:
		return _rules.rough_step_cost
	return 1.0


# Carriers step over channels.
func _is_blocked(hex: Vector2i) -> bool:
	var building := _buildings.get_at(hex)
	return building != null and not building.definition.carries_water


func _on_building_removed(hex: Vector2i) -> void:
	_to_production.erase(hex)
	forget()
