class_name SupplyLine extends RefCounted
## What one settlement sends to the megaproject that is being built. Goods that no longer
## fit into its full stores pile up in a yard of any size, and wagons take them from
## there. If the player wants, they also take from the stores.

const SHARES: Array[float] = [1.0, 0.75, 0.5, 0.25]

## Of the settlement it belongs to.
var region: Vector2i
## How many the player gave it. Those on the way may still be more or fewer.
var wagons := 0
## Stores that are fuller than this are used too. At 1.0 only the yard is.
var kept_share := 1.0
var yard: Dictionary[ResourceDef, float] = {}

## The trip its wagons are on, or null while they wait at home.
var journey: Journey
var is_returning := false
var wagons_out := 0
## What they carry now.
var cargo: Dictionary[ResourceDef, float] = {}

# What the megaproject needs and nobody has for it yet. Shared by all lines.
var _wanted: Dictionary[ResourceDef, float]


func _init(in_region: Vector2i, wanted: Dictionary[ResourceDef, float]) -> void:
	region = in_region
	_wanted = wanted


## Whether anything in its yard will get there.
func is_active() -> bool:
	return wagons > 0 or journey != null


## How much more of something has a use in the yard.
func get_room(resource: ResourceDef) -> float:
	return _wanted.get(resource, 0.0) if wagons > 0 else 0.0


## Puts what is needed into the yard and returns how much that was.
func take(resource: ResourceDef, amount: float) -> float:
	var taken := minf(amount, get_room(resource))
	if taken <= 0.0:
		return 0.0
	_wanted[resource] -= taken
	Amounts.add(yard, resource, taken)
	return taken


func to_save_data() -> Dictionary:
	return {"region": region, "wagons": wagons, "kept_share": kept_share,
			"yard": Amounts.to_save_data(yard),
			"journey": {} if journey == null else journey.to_save_data(),
			"is_returning": is_returning, "wagons_out": wagons_out,
			"cargo": Amounts.to_save_data(cargo)}


func load_save_data(data: Dictionary, map: WorldMap, catalog: Catalog) -> void:
	wagons = int(data.wagons)
	kept_share = data.kept_share
	yard = Amounts.from_save_data(data.yard, catalog)
	cargo = Amounts.from_save_data(data.cargo, catalog)
	if not data.journey.is_empty():
		journey = Journey.from_save_data(data.journey, map)
	if journey == null:
		# The way is gone, but not what was on it.
		Amounts.add_all(yard, cargo)
		cargo.clear()
		return
	is_returning = data.is_returning
	wagons_out = int(data.wagons_out)
