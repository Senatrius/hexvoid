class_name SitePicker extends RefCounted
## Finds a good spot, not the perfect one: near the camp, with work in reach, and
## not on top of fields or trees that something else needs.

## Land up to this far from the camp is worth searching first.
const NEARBY := 16

## What sees this far is built to look around.
const LOOKOUT_SIGHT := 8

var _world: World
var _settlement: Settlement
var _field: TileDef


func _init(world: World) -> void:
	_world = world
	_settlement = world.current
	_field = world.catalog.rules.exploration.starting_tile


func pick(definition: BuildingDef) -> Vector2i:
	return _get_best(_settlement.construction.sites.get_sites(definition),
			_score.bind(definition))


func is_mined(deposit: ResourceDef) -> bool:
	return _settlement.mining.get_mines().any(func(mine: BuildingInstance) -> bool:
		return _settlement.mining.get_deposit(mine) == deposit)


## Only land that a farm looks after, the fastest first.
func pick_field() -> Vector2i:
	var hexes := _settlement.construction.sites.get_planting_sites(_field).filter(
			func(hex: Vector2i) -> bool:
				return not _settlement.land.get_gatherers(_field, hex).is_empty() \
						and not _settlement.land.has_forest(hex) \
						and not _settlement.buildings.touches_town(hex))
	return _get_best(hexes, func(hex: Vector2i) -> float:
		return -_settlement.land.get_expected_grow_seconds(_field, hex))


func _get_best(hexes: Array[Vector2i], score: Callable) -> Vector2i:
	var best := RegionMap.NOWHERE
	var highest := -INF
	for hex in hexes:
		var value: float = score.call(hex)
		if value > highest:
			best = hex
			highest = value
	return best


func _score(hex: Vector2i, definition: BuildingDef) -> float:
	var score := -0.3 * HexMath.distance(hex, _settlement.buildings.center)
	if definition.is_mine():
		return score - (100.0 if is_mined(_settlement.map.get_known_deposit(hex)) else 0.0)
	if definition.gathering != null:
		return score + (_count_room_for_fields(hex)
				if definition.gathering.resource_tiles.has(_field)
				else float(_settlement.land.get_spots(definition, hex).size()))
	if definition.reveal_radius >= LOOKOUT_SIGHT:
		return score + _count_hidden(hex, definition.reveal_radius)
	# In town, keep off trees and farmland, and leave the town room to grow.
	if _settlement.land.has_forest(hex):
		score -= 1.0
	if not _settlement.land.get_gatherers(_field, hex).is_empty():
		score -= 1.0
	return score


func _count_room_for_fields(center: Vector2i) -> float:
	var room := 0.0
	for hex in HexMath.hexes_in_range(center, 2):
		if _settlement.land.get_planted(hex) != null:
			room += 2.0 if _settlement.land.get_gatherers(_field, hex).is_empty() else 0.0
		elif _settlement.construction.sites.is_free(hex) and not _settlement.land.has_forest(hex) \
				and _settlement.map.get_obstacle(_field, hex) == TileDef.Obstacle.NONE:
			room += 4.0 / _settlement.land.get_expected_grow_seconds(_field, hex)
	return room


# Hidden land near the camp counts most, so it searches the surroundings first.
func _count_hidden(center: Vector2i, radius: int) -> float:
	var count := 0.0
	for hex in HexMath.hexes_in_range(center, radius):
		if _settlement.map.terrain.has_hex(hex) and not _settlement.map.revealed.has(hex):
			var distance := HexMath.distance(hex, _settlement.buildings.center)
			count += 1.0 if distance <= NEARBY else 0.2
	return count
