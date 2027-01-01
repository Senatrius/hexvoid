class_name BuildingSites extends RefCounted
## Where something may be built. Says nothing about prices.

var _map: RegionMap
var _buildings: Buildings
var _land: Land


func _init(map: RegionMap, buildings: Buildings, land: Land) -> void:
	_map = map
	_buildings = buildings
	_land = land


## Whether a hex is known, usable land with nothing on it but trees.
func is_free(hex: Vector2i) -> bool:
	return _map.revealed.has(hex) and _map.terrain.soil.has(hex) \
			and hex != _buildings.center and _buildings.get_at(hex) == null \
			and _land.get_planted(hex) == null and not _map.ruins.has(hex) \
			and not _map.landmarks.has(hex) and not _map.is_protected_forest(hex) \
			and not _map.is_ice(hex) and not _map.project_hexes.has(hex)


func can_place(definition: BuildingDef, hex: Vector2i) -> bool:
	return definition.placement_rules.any(func(rule: BuildingDef.Placement) -> bool:
		return _allows(rule, hex)) and _has_work(definition, hex)


func get_sites(definition: BuildingDef) -> Array[Vector2i]:
	return _map.revealed.keys().filter(
			func(hex: Vector2i) -> bool: return can_place(definition, hex))


## Planted tiles spread out from the buildings that gather them. A forest in the
## way is cleared.
func can_plant(tile: TileDef, hex: Vector2i) -> bool:
	if not is_free(hex) or _land.has(tile, hex) \
			or _map.get_obstacle(tile, hex) != TileDef.Obstacle.NONE:
		return false
	var gatherers := _land.get_gatherers_of(tile)
	if gatherers.is_empty():
		return false
	return HexMath.neighbors(hex).any(func(near: Vector2i) -> bool:
		return _land.has(tile, near) or gatherers.has(_buildings.get_at(near)))


func get_planting_sites(tile: TileDef) -> Array[Vector2i]:
	return _map.revealed.keys().filter(
			func(hex: Vector2i) -> bool: return can_plant(tile, hex))


func _allows(rule: BuildingDef.Placement, hex: Vector2i) -> bool:
	match rule:
		BuildingDef.Placement.SETTLEMENT:
			return is_free(hex) and _buildings.touches_town(hex)
		BuildingDef.Placement.ANY:
			return is_free(hex) and not _land.has_forest(hex)
		BuildingDef.Placement.FOREST:
			return is_free(hex) and _land.has_forest(hex)
		BuildingDef.Placement.DEPOSIT:
			return _map.get_known_deposit(hex) != null and _buildings.get_at(hex) == null
		BuildingDef.Placement.MOUNTAIN:
			return _map.revealed.has(hex) and _map.terrain.mountains.has(hex) \
					and not _map.deposits.has(hex) and _buildings.get_at(hex) == null
		BuildingDef.Placement.SHORE:
			return is_free(hex) and not _land.has_forest(hex) and _map.is_shore(hex)
		BuildingDef.Placement.COLD:
			# Hot springs and other vents don't count, or vents couldn't overlap.
			return is_free(hex) and TerrainMap.is_cold(_map.terrain.get_climate(hex))
		BuildingDef.Placement.WATERWAY:
			return is_free(hex) and _map.is_waterside(hex)
	return false


# A building that gathers what grows wild has to reach some. For planted tiles
# only the first one does, or it would have nothing to start from.
func _has_work(definition: BuildingDef, hex: Vector2i) -> bool:
	if definition.gathering == null or definition.gathering.resource_tiles.is_empty():
		return true
	var is_planted := definition.gathering.resource_tiles.any(func(tile: TileDef) -> bool:
		return tile.origin == TileDef.Origin.PLANTED)
	if is_planted and _buildings.count(definition) > 0:
		return true
	return not _land.get_spots(definition, hex).is_empty()
