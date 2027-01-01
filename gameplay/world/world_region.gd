class_name WorldRegion extends RefCounted
## One region on the map of the world. Its kind can be seen from some way off, the
## rest is known once scouts have been there.

var hex: Vector2i
var kind: RegionDef
## Only places where people live have a name.
var display_name := ""
## The same seed always gives the same land there.
var map_seed := 0
## Whether it is within sight of land that has been scouted.
var is_seen := false
var is_scouted := false

var soil := TerrainMap.Soil.NORMAL
var has_river := false
var ores: Array[ResourceDef] = []
## Null for the sea and for home.
var speciality: SpecialityDef
## Something worth finding, or null.
var place: PlaceDef
## How much of it is still there, from 1.0 to 0.0.
var place_left := 0.0
## A wonder that lies here in ruins or has been restored, or null.
var wonder: WonderDef
## Whoever keeps others away from it, or null.
var guard: GuardDef
var guard_strength := 0.0


## Its name, or what kind of land it is.
func get_title() -> String:
	return kind.display_name if display_name.is_empty() else display_name


## A place that goes down floor by floor, or null.
func get_delve() -> DelveDef:
	return place as DelveDef


func has_finds() -> bool:
	return place != null and place_left > 0.0


func to_save_data() -> Dictionary:
	return {"hex": hex, "kind": String(kind.id), "name": display_name, "seed": map_seed,
			"is_seen": is_seen, "is_scouted": is_scouted, "soil": soil, "has_river": has_river,
			"ores": ores.map(func(ore: ResourceDef) -> String: return String(ore.id)),
			"speciality": "" if speciality == null else String(speciality.id),
			"place": "" if place == null else String(place.id), "place_left": place_left,
			"wonder": "" if wonder == null else String(wonder.id),
			"guard": "" if guard == null else String(guard.id), "guard_strength": guard_strength}


## Null if its kind no longer exists in the game.
static func from_save_data(data: Dictionary, catalog: Catalog) -> WorldRegion:
	if not catalog.regions.has(StringName(data.kind)):
		return null
	var region := WorldRegion.new()
	region.hex = data.hex
	region.kind = catalog.regions[StringName(data.kind)]
	region.display_name = data.name
	region.map_seed = int(data.seed)
	# Once, everything could be seen from the start.
	region.is_seen = data.get("is_seen", true)
	region.is_scouted = data.is_scouted
	region.soil = int(data.soil) as TerrainMap.Soil
	region.has_river = data.has_river
	for id: String in data.ores:
		if catalog.resources.has(StringName(id)):
			region.ores.append(catalog.resources[StringName(id)])
	region.speciality = catalog.specialities.get(StringName(data.speciality))
	region.place = catalog.places.get(StringName(data.get("place", "")))
	region.place_left = data.get("place_left", 0.0)
	region.wonder = catalog.wonders.get(StringName(data.get("wonder", "")))
	region.guard = catalog.guards.get(StringName(data.get("guard", "")))
	region.guard_strength = data.get("guard_strength", 0.0)
	return region
