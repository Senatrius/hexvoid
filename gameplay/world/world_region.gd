class_name WorldRegion extends RefCounted
## One region on the map of the world. Its kind is known from the start, the rest
## once scouts have been there.

var hex: Vector2i
var kind: RegionDef
var display_name := ""
## The same seed always gives the same land there.
var map_seed := 0
var is_scouted := false

var soil := TerrainMap.Soil.NORMAL
var has_river := false
var ores: Array[ResourceDef] = []
## Null for the sea and for home.
var speciality: SpecialityDef


func to_save_data() -> Dictionary:
	return {"hex": hex, "kind": String(kind.id), "name": display_name, "seed": map_seed,
			"is_scouted": is_scouted, "soil": soil, "has_river": has_river,
			"ores": ores.map(func(ore: ResourceDef) -> String: return String(ore.id)),
			"speciality": "" if speciality == null else String(speciality.id)}


## Null if its kind no longer exists in the game.
static func from_save_data(data: Dictionary, catalog: Catalog) -> WorldRegion:
	if not catalog.regions.has(StringName(data.kind)):
		return null
	var region := WorldRegion.new()
	region.hex = data.hex
	region.kind = catalog.regions[StringName(data.kind)]
	region.display_name = data.name
	region.map_seed = int(data.seed)
	region.is_scouted = data.is_scouted
	region.soil = int(data.soil) as TerrainMap.Soil
	region.has_river = data.has_river
	for id: String in data.ores:
		if catalog.resources.has(StringName(id)):
			region.ores.append(catalog.resources[StringName(id)])
	region.speciality = catalog.specialities.get(StringName(data.speciality))
	return region
