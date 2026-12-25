class_name DiscoveryPlaces extends RefCounted
## Looks for what some discoveries need on the map before they can be made.

static func has_place(discovery: DiscoveryDef, settlement: Settlement, map: WorldMap) -> bool:
	match discovery.needs_place:
		DiscoveryDef.Place.HOME_IN_COLD:
			return settlement.buildings.get_homes().any(func(home: BuildingInstance) -> bool:
				return map.get_climate(home.position) in [
						TerrainMap.Climate.FREEZING, TerrainMap.Climate.COLD])
		DiscoveryDef.Place.FIELD_IN_HOT:
			return _has_planted(settlement, func(hex: Vector2i) -> bool:
				return map.get_climate(hex) in [
						TerrainMap.Climate.HOT, TerrainMap.Climate.SCORCHING])
		DiscoveryDef.Place.FIELD_BY_MOUNTAIN:
			return _has_planted(settlement, map.is_by_mountain)
		DiscoveryDef.Place.MINE_ON_LANDMARK:
			return settlement.mining.get_mines().any(func(mine: BuildingInstance) -> bool:
				return map.landmarks.has(mine.position) \
						and map.landmarks[mine.position].id == discovery.landmark_id)
	return true


static func _has_planted(settlement: Settlement, is_right: Callable) -> bool:
	return settlement.land.tiles.any(func(tile: TileDef) -> bool:
		return tile.origin == TileDef.Origin.PLANTED \
				and settlement.land.get_hexes(tile).any(is_right))
