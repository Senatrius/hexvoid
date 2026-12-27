class_name Outpost extends RefCounted
## One camp in another region, and the wagon that goes between it and home.

var definition: OutpostDef
var hex: Vector2i
## The settlement it sends everything to.
var home: Vector2i
## How often it was improved.
var level := 0
## False while the builders are still on their way.
var is_built := false
## Gathered, but not yet on a wagon.
var waiting := 0.0

## The trip its wagon, or at first its builders, are on. Null while the wagon stands
## at the outpost.
var journey: Journey
var is_homeward := false
var cargo := 0.0


func to_save_data() -> Dictionary:
	return {"definition": String(definition.id), "hex": hex, "home": home, "level": level,
			"is_built": is_built, "waiting": waiting, "is_homeward": is_homeward,
			"cargo": cargo, "journey": {} if journey == null else journey.to_save_data()}


## Null if this kind no longer exists in the game.
static func from_save_data(data: Dictionary, map: WorldMap, catalog: Catalog) -> Outpost:
	if not catalog.outposts.has(StringName(data.definition)):
		return null
	var outpost := Outpost.new()
	outpost.definition = catalog.outposts[StringName(data.definition)]
	outpost.hex = data.hex
	outpost.home = data.home
	outpost.level = int(data.level)
	outpost.waiting = data.waiting
	if not data.journey.is_empty():
		outpost.journey = Journey.from_save_data(data.journey, map)
	# Without their way, the builders are simply there.
	outpost.is_built = data.is_built or outpost.journey == null
	if outpost.journey != null:
		outpost.is_homeward = data.is_homeward
		outpost.cargo = data.cargo
	return outpost
