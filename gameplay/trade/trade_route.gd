class_name TradeRoute extends RefCounted
## One kind of goods that goes from one settlement to another, again and again.

var from: Vector2i
var to: Vector2i
var resource: ResourceDef
## How full the stores at the target are kept.
var fill_share := 0.5
## How many the player gave it. Those on the way may still be more or fewer.
var wagons := 0
## Whether it is a single trip that [RoadTrade] sent, and not the player.
var is_automatic := false

## The trip its wagons are on, or null while they wait at home.
var journey: Journey
var is_returning := false
var wagons_out := 0
## What they carry now.
var cargo := 0.0


func _init(start: Vector2i, target: Vector2i, goods: ResourceDef) -> void:
	from = start
	to = target
	resource = goods


func touches(region: Vector2i) -> bool:
	return region == from or region == to


func to_save_data() -> Dictionary:
	return {"from": from, "to": to, "resource": String(resource.id), "fill_share": fill_share,
			"wagons": wagons, "journey": {} if journey == null else journey.to_save_data(),
			"is_returning": is_returning, "wagons_out": wagons_out, "cargo": cargo,
			"is_automatic": is_automatic}


## Null if its goods no longer exist in the game.
static func from_save_data(data: Dictionary, map: WorldMap, catalog: Catalog) -> TradeRoute:
	var goods: ResourceDef = catalog.resources.get(StringName(data.resource))
	if goods == null:
		return null
	var route := TradeRoute.new(data.from, data.to, goods)
	route.fill_share = data.fill_share
	route.wagons = int(data.wagons)
	route.is_automatic = data.get("is_automatic", false)
	if not data.journey.is_empty():
		route.journey = Journey.from_save_data(data.journey, map)
	if route.journey != null:
		route.is_returning = data.is_returning
		route.wagons_out = int(data.wagons_out)
		route.cargo = data.cargo
	return route
