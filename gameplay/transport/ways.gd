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
# Where the player told some of them to send, instead of the nearest building.
var _chosen: Dictionary[Vector2i, Vector2i] = {}
var _to_camp: Dictionary[Vector2i, Way] = {}
var _to_target: Dictionary[Vector2i, Way] = {}
var _targets: Dictionary[Vector2i, Vector2i] = {}
# By where they lead to.
var _searches: Dictionary[Vector2i, WaySearch] = {}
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
	roads.hexes_changed.connect(forget)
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


## Whether carriers cross water without getting wet.
func has_bridges() -> bool:
	return _modifiers.get_factor(ModifierDef.Stat.WATER_SPEED) > 1.0


## Whether carriers go over water by boat.
func has_boats() -> bool:
	return _modifiers.get_factor(ModifierDef.Stat.RIVER_SPEED) > 1.0


# --- Supply routes ---

func sends_to_production(hex: Vector2i) -> bool:
	return _to_production.has(hex)


func set_sends_to_production(hex: Vector2i, is_on: bool) -> void:
	if is_on:
		_to_production[hex] = true
	else:
		_to_production.erase(hex)
		_chosen.erase(hex)
	forget()


## Sends goods to a building of the player's choice as long as it uses them. Returns
## false if it doesn't, or if nobody can walk there.
func choose_target(hex: Vector2i, target: Vector2i) -> bool:
	if not get_possible_targets(hex).has(target):
		return false
	_chosen[hex] = target
	set_sends_to_production(hex, true)
	return true


## Whether the goods go where the player wanted, not just to the nearest building.
func is_target_chosen(hex: Vector2i) -> bool:
	return _chosen.has(hex) and get_target(hex) == _chosen[hex]


## Every building that uses something made on [param hex].
func get_possible_targets(hex: Vector2i) -> Array[Vector2i]:
	_find_all()
	var building := _buildings.get_at(hex)
	var targets: Array[Vector2i] = []
	if not can_send_to_production(building):
		return targets
	for user in _buildings.get_all():
		if _can_supply(building, user) and _find_way(hex, user.position).exists():
			targets.append(user.position)
	return targets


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
	return {"to_production": _to_production.keys(), "chosen": Dictionary(_chosen)}


func load_save_data(data: Dictionary) -> void:
	for hex: Vector2i in data.to_production:
		_to_production[hex] = true
	_chosen.assign(data.get("chosen", {}))
	forget()


# --- Finding ways ---

func _find_all() -> void:
	if not _are_old:
		return
	_are_old = false
	_to_camp.clear()
	_to_target.clear()
	_targets.clear()
	_searches.clear()
	for building in _buildings.get_all():
		if building.needs_carrier():
			var hex := building.position
			_to_camp[hex] = _find_way(hex, _buildings.center)
			if sends_to_production(hex):
				_find_target(building)


# The one the player chose, or else the nearest building that uses the goods, by how
# long the walk takes.
func _find_target(building: BuildingInstance) -> void:
	var hex := building.position
	var shortest := INF
	for user in _buildings.get_all():
		if not _can_supply(building, user):
			continue
		var way := _find_way(hex, user.position)
		var is_chosen: bool = _chosen.get(hex, NOWHERE) == user.position
		if way.exists() and (is_chosen or way.seconds < shortest):
			shortest = way.seconds
			_to_target[hex] = way
			_targets[hex] = user.position
			if is_chosen:
				return


func _can_supply(building: BuildingInstance, user: BuildingInstance) -> bool:
	var used := _goods.get_ingredients(user)
	return _goods.get_products(building).any(
			func(resource: ResourceDef) -> bool: return used.has(resource))


# Empty if there is no way.
func _find_way(from: Vector2i, to: Vector2i) -> Way:
	if not _searches.has(to):
		_searches[to] = WaySearch.new(to, _get_step_cost.bind(to))
	var way := Way.new()
	way.hexes = _searches[to].find(from)
	if way.exists():
		way.seconds = _searches[to].get_cost(from) / _get_hexes_per_second()
	return way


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
		return _get_water_cost()
	if not _map.terrain.has_hex(hex) or _map.terrain.mountains.has(hex) \
			or _is_blocked(hex) or _map.project_hexes.has(hex):
		return INF
	if _roads.roads.has(hex):
		return 1.0 / _get_road_speed()
	if _land.has_forest(hex) or _land.get_planted(hex) != null:
		return _rules.rough_step_cost
	return 1.0


# By boat if there are any, or else on foot or on a bridge.
func _get_water_cost() -> float:
	var road_cost := 1.0 / _get_road_speed()
	if has_boats():
		return road_cost / _modifiers.get_factor(ModifierDef.Stat.RIVER_SPEED)
	return maxf(road_cost, _rules.wading_step_cost
			/ _modifiers.get_factor(ModifierDef.Stat.WATER_SPEED))


# Carriers step over channels.
func _is_blocked(hex: Vector2i) -> bool:
	var building := _buildings.get_at(hex)
	return building != null and not building.definition.carries_water


func _on_building_removed(hex: Vector2i) -> void:
	_to_production.erase(hex)
	_chosen.erase(hex)
	for from: Vector2i in _chosen.keys():
		if _chosen[from] == hex:
			_chosen.erase(from)
	forget()
