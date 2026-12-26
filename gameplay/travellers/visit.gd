class_name Visit extends RefCounted
## A traveller at the market now, and what they offer.

var definition: TravellerDef
var person := ""
## Of the settlement they came to.
var region := World.HOME
var seconds_left := 0.0
var wants: Dictionary[ResourceDef, float] = {}
var gives: Dictionary[ResourceDef, float] = {}
var joins_as_worker := false
## For a guide: the hidden hex shown, or NOWHERE.
var reveal_hex := RegionMap.NOWHERE
## For a prospector: the cave explored, or NOWHERE.
var cave_hex := RegionMap.NOWHERE
## For a blessing: how much faster workers work, and for how long.
var blessing := 0.0
var blessing_seconds := 0.0


func to_save_data() -> Dictionary:
	return {"kind": String(definition.id), "person": person, "region": region,
			"seconds_left": seconds_left,
			"wants": Amounts.to_save_data(wants), "gives": Amounts.to_save_data(gives),
			"joins_as_worker": joins_as_worker, "reveal_hex": reveal_hex, "cave_hex": cave_hex,
			"blessing": blessing, "blessing_seconds": blessing_seconds}


## Null if this kind of traveller no longer exists in the game.
static func from_save_data(data: Dictionary, catalog: Catalog) -> Visit:
	var visit := Visit.new()
	visit.definition = catalog.travellers.get(StringName(data.kind))
	visit.person = data.person
	visit.seconds_left = data.seconds_left
	visit.wants = Amounts.from_save_data(data.wants, catalog)
	visit.gives = Amounts.from_save_data(data.gives, catalog)
	visit.joins_as_worker = data.joins_as_worker
	visit.reveal_hex = data.reveal_hex
	visit.cave_hex = data.cave_hex
	visit.blessing = data.blessing
	visit.blessing_seconds = data.blessing_seconds
	return null if visit.definition == null else visit
