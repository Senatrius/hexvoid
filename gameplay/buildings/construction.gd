class_name Construction extends RefCounted
## Building, rebuilding, planting and taking down, all in one step: check, pay,
## change the map. The parts it is made of know the details.

enum Problem {
	NONE,
	NOTHING_THERE,
	LAST_FIELD, ## Without any field there could never be a farmstead again.
	WORKERS_NEED_ROOM,
	CAMP, ## Everything else is built around it.
}

var sites: BuildingSites
var prices: Prices
var spending: Spending

var _map: RegionMap
var _buildings: Buildings
var _land: Land
var _storage: CampStorage
var _workforce: Workforce
var _discoveries: Discoveries
var _projects: Projects
var _sight: Sight
var _rules: ExplorationRules
# Climates with something built in them, the camp's included.
var _settled_climates: Dictionary[TerrainMap.Climate, bool] = {}


func _init(map: RegionMap, buildings: Buildings, land: Land, storage: CampStorage,
		workforce: Workforce, discoveries: Discoveries, projects: Projects,
		modifiers: Modifiers, sight: Sight, rules: GameRules) -> void:
	_map = map
	_buildings = buildings
	_land = land
	_storage = storage
	_workforce = workforce
	_discoveries = discoveries
	_projects = projects
	_sight = sight
	_rules = rules.exploration
	sites = BuildingSites.new(map, buildings, land)
	prices = Prices.new(buildings, land, modifiers)
	spending = Spending.new(rules.buildings)
	_settled_climates[map.get_climate(buildings.center)] = true


# --- New buildings ---

## Whether the player can see that a kind of building exists: discovered, what has to
## stand first does, and it isn't the only one there can be. One that no discovery told
## about only shows once everything it costs has been seen before.
func is_known(definition: BuildingDef) -> bool:
	return _discoveries.allow(definition) and not definition.placement_rules.is_empty() \
			and not (definition.grows_in_place and _buildings.count(definition) > 0) \
			and (definition.needs_project == null
					or _projects.is_finished(definition.needs_project)) \
			and (definition.built_after == null or _buildings.count(definition.built_after) > 0) \
			and (_is_told_about(definition)
					or _storage.is_known(definition.cost if definition.first_cost.is_empty()
							else definition.first_cost))


## Better versions are only reached by rebuilding.
func can_afford(definition: BuildingDef, hex := RegionMap.NOWHERE) -> bool:
	return definition.tier <= 1 and is_known(definition) \
			and _storage.can_pay(prices.get_building_cost(definition, hex))


func build(definition: BuildingDef, hex: Vector2i) -> bool:
	if not can_afford(definition, hex) or not sites.can_place(definition, hex):
		return false
	_pay(hex, prices.get_building_cost(definition, hex))
	_storage.store_all(_land.clear(hex))
	# An old delve was dug deep long ago.
	if definition.tier_upgrade != null and _map.landmarks.has(hex) \
			and _map.landmarks[hex].effect == LandmarkDef.Effect.OLD_DELVE:
		definition = definition.tier_upgrade
	_sight.look_from(_buildings.build(definition, hex))
	return true


## For free, such as by settlers who just arrived. Has to be a place where it can stand.
func put_up(definition: BuildingDef, hex: Vector2i) -> void:
	_storage.store_all(_land.clear(hex))
	_sight.look_from(_buildings.build(definition, hex))


# --- Better versions ---

## What the building on a hex can be rebuilt into, or null if there is nothing
## better or it isn't known yet.
func get_next_tier(hex: Vector2i) -> BuildingDef:
	var building := _buildings.get_at(hex)
	if building == null or building.definition.tier_upgrade == null:
		return null
	var next := building.definition.tier_upgrade
	return next if _discoveries.allow(next) \
			and (_is_told_about(next) or _storage.is_known(next.cost)) else null


## What a better version costs that the settlement never had so far.
func get_unseen_costs(definition: BuildingDef) -> Array[ResourceDef]:
	return definition.cost.keys().filter(func(resource: ResourceDef) -> bool:
		return not _storage.is_known({resource: 1.0}))


func can_rebuild(hex: Vector2i) -> bool:
	var next := get_next_tier(hex)
	return next != null and _storage.can_pay(prices.get_building_cost(next, hex))


func get_rebuildable_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for building in _buildings.get_all():
		if can_rebuild(building.position):
			result.append(building.position)
	return result


func rebuild(hex: Vector2i) -> bool:
	if not can_rebuild(hex):
		return false
	var next := get_next_tier(hex)
	_pay(hex, prices.get_building_cost(next, hex))
	_buildings.rebuild(hex, next)
	_sight.look_from(_buildings.get_at(hex))
	return true


# Whether the player made a discovery for it, and so will look for it.
func _is_told_about(definition: BuildingDef) -> bool:
	return definition.discovery_req.any(func(discovery: DiscoveryDef) -> bool:
		return not discovery.is_given)


# --- Planting ---

## Planted tiles become known with the first building that gathers them.
func is_tile_known(tile: TileDef) -> bool:
	return tile.origin == TileDef.Origin.PLANTED and _discoveries.allow(tile) \
			and not _land.get_gatherers_of(tile).is_empty()


func can_afford_tile(tile: TileDef, hex := RegionMap.NOWHERE) -> bool:
	return is_tile_known(tile) and _storage.can_pay(prices.get_tile_cost(tile, hex))


func plant(tile: TileDef, hex: Vector2i) -> bool:
	if not can_afford_tile(tile, hex) or not sites.can_plant(tile, hex):
		return false
	_pay(hex, prices.get_tile_cost(tile, hex))
	_storage.store_all(_land.clear(hex))
	_land.plant(tile, hex)
	_sight.look_from_tile(hex)
	return true


## For free, like [method put_up]. Returns false if nothing can be planted there.
func put_up_tile(tile: TileDef, hex: Vector2i) -> bool:
	if not sites.can_plant(tile, hex):
		return false
	_storage.store_all(_land.clear(hex))
	_land.plant(tile, hex)
	_sight.look_from_tile(hex)
	return true


## For free, like [method put_up]. Returns false if nothing can be planted there.
func put_up_tile(tile: TileDef, hex: Vector2i) -> bool:
	if not sites.can_plant(tile, hex):
		return false
	_storage.store_all(_land.clear(hex))
	_land.plant(tile, hex)
	_sight.look_from_tile(hex)
	return true


# --- Taking down ---

## Why what is on a hex can't be taken down.
func get_problem(hex: Vector2i) -> Problem:
	if _land.get_planted(hex) != null:
		return Problem.LAST_FIELD if _land.count_planted() == 1 else Problem.NONE
	var building := _buildings.get_at(hex)
	if building == null:
		return Problem.NOTHING_THERE
	if hex == _buildings.center:
		return Problem.CAMP
	if _workforce.get_housing() - _workforce.get_room(building.definition, hex) \
			< _workforce.count and building.definition.pop_capacity > 0:
		return Problem.WORKERS_NEED_ROOM
	return Problem.NONE


## Takes down a building or field. Its workers become idle, and cleared trees
## don't come back.
func demolish(hex: Vector2i) -> bool:
	if get_problem(hex) != Problem.NONE:
		return false
	_storage.store_all(spending.get_refund(hex))
	spending.forget(hex)
	if _land.get_planted(hex) != null:
		_land.clear(hex)
	_buildings.remove(hex)
	return true


# --- Saving ---

func to_save_data() -> Dictionary:
	return {"spent": spending.to_save_data(), "settled_climates": _settled_climates.keys()}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	spending.load_save_data(data.spent, catalog)
	for climate: int in data.settled_climates:
		_settled_climates[climate as TerrainMap.Climate] = true


func _pay(hex: Vector2i, cost: Dictionary[ResourceDef, float]) -> void:
	_storage.pay(cost)
	spending.remember(hex, cost)
	# The first thing in a new climate teaches something.
	var climate := _map.get_climate(hex)
	if not _settled_climates.has(climate):
		_settled_climates[climate] = true
		_storage.store_all(_rules.new_climate_reward)
