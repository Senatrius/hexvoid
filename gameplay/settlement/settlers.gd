class_name Settlers extends RefCounted
## What people put up by themselves when they arrive in a new place, so nobody has to
## start from nothing every time. Costs nothing: it is part of founding a settlement.

var _settlement: Settlement
var _discoveries: Discoveries


func _init(settlement: Settlement, discoveries: Discoveries) -> void:
	_settlement = settlement
	_discoveries = discoveries


## One of each in [param definitions], in that order. Skips what nobody knows yet and
## what this land has no place for. Around farms they plant up to [param fields] fields.
func put_up(definitions: Array[BuildingDef], fields: int) -> void:
	for definition in definitions:
		if not _discoveries.allow(definition):
			continue
		var best := _get_best_version(definition)
		var hex := _find_place(best)
		if hex == RegionMap.NOWHERE:
			continue
		_settlement.construction.put_up(best, hex)
		var tile := _get_planted_tile(best)
		if tile != null:
			_plant_around(hex, best, tile, fields)


# As good as they know how, but nothing that would use up goods they don't have.
func _get_best_version(definition: BuildingDef) -> BuildingDef:
	var best := definition
	while best.tier_upgrade != null and best.tier_upgrade.upkeep.is_empty() \
			and _discoveries.allow(best.tier_upgrade):
		best = best.tier_upgrade
	return best


# Where there is most to do, and close to the camp.
func _find_place(definition: BuildingDef) -> Vector2i:
	var best := RegionMap.NOWHERE
	var most := -INF
	var tile := _get_planted_tile(definition)
	for hex in _settlement.construction.sites.get_sites(definition):
		var distance := HexMath.distance(hex, _settlement.buildings.center)
		var work := _count_fertile(hex, definition, tile) if tile != null \
				else _settlement.land.get_spots(definition, hex).size()
		if work - distance > most:
			best = hex
			most = work - distance
	return best


func _count_fertile(hex: Vector2i, definition: BuildingDef, tile: TileDef) -> int:
	return HexMath.hexes_in_range(hex, _settlement.land.get_reach(definition, hex)).filter(
			_is_fertile.bind(tile)).size()


func _is_fertile(hex: Vector2i, tile: TileDef) -> bool:
	return _settlement.construction.sites.is_free(hex) \
			and _settlement.map.get_obstacle(tile, hex) == TileDef.Obstacle.NONE


func _plant_around(hex: Vector2i, definition: BuildingDef, tile: TileDef, count: int) -> void:
	# The nearest first, because fields spread out from the farm.
	var hexes := HexMath.hexes_in_range(hex, _settlement.land.get_reach(definition, hex))
	hexes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return HexMath.distance(a, hex) < HexMath.distance(b, hex))
	for near in hexes:
		if count > 0 and _settlement.construction.put_up_tile(tile, near):
			count -= 1


# What has to be planted before the building has anything to do. Or null.
static func _get_planted_tile(definition: BuildingDef) -> TileDef:
	if definition.gathering != null:
		for tile in definition.gathering.resource_tiles:
			if tile.origin == TileDef.Origin.PLANTED:
				return tile
	return null
