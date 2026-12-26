class_name RegionLand extends RefCounted
## The land behind one hex of the world, made from what scouts report about it. The
## same region always has the same land.

## What scouts mean with "mostly rich" and the like: shares of the land that isn't
## frozen, and how much is, where it is cold enough.
const SOIL_SHARES: Dictionary[TerrainMap.Soil, Dictionary] = {
	TerrainMap.Soil.POOR: {"poor": 0.7, "rich": 0.05, "frozen": 0.4},
	TerrainMap.Soil.NORMAL: {"poor": 0.25, "rich": 0.15, "frozen": 0.2},
	TerrainMap.Soil.RICH: {"poor": 0.1, "rich": 0.55, "frozen": 0.1},
	TerrainMap.Soil.FROZEN: {"poor": 0.8, "rich": 0.0, "frozen": 0.85},
}
## Not every land has a hollow where a river could run, so it is tried a few times.
const MAX_TRIES := 20

var terrain: TerrainMap
var layout: StartingLayout


static func make(region: WorldRegion, catalog: Catalog) -> RegionLand:
	var land := RegionLand.new()
	var hexes := HexMath.nearest_hexes(Vector2i.ZERO, catalog.rules.world.region_size)
	for i in MAX_TRIES:
		land.terrain = TerrainMap.generate(hexes, region.map_seed + i * 1000,
				region.kind.climates, _get_shares(region), region.has_river)
		if not region.has_river or not land.terrain.water.is_empty():
			break
	land.layout = StartingLayout.generate_for_region(
			land.terrain, region.map_seed, catalog, region.ores)
	return land


# What differs from land of the same climate at home.
static func _get_shares(region: WorldRegion) -> Dictionary[TerrainMap.Climate, Dictionary]:
	var shares: Dictionary[TerrainMap.Climate, Dictionary] = {}
	for climate in region.kind.climates:
		var changes := SOIL_SHARES[region.soil].duplicate()
		if not TerrainMap.is_cold(climate):
			changes.erase("frozen")
		if region.kind.mountain_share >= 0.0:
			changes.mountain = region.kind.mountain_share
		shares[climate] = changes
	return shares
