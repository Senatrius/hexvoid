class_name MegaprojectSite extends RefCounted
## One megaproject that is being built: which parts it has and what has been delivered
## for each. For a road that is one stretch, and every region on the way is a part.

class Part:
	var display_name := ""
	var region: Vector2i
	var cost: Dictionary[ResourceDef, float] = {}
	var delivered: Dictionary[ResourceDef, float] = {}

	func get_missing(resource: ResourceDef) -> float:
		return maxf(cost.get(resource, 0.0) - delivered.get(resource, 0.0), 0.0)

	func is_finished() -> bool:
		return cost.keys().all(func(resource: ResourceDef) -> bool:
			return get_missing(resource) <= Stockpile.CLOSE_ENOUGH)

	## From 0.0 to 1.0. Every kind of goods counts the same.
	func get_progress() -> float:
		var share := 0.0
		for resource in cost:
			share += (1.0 - get_missing(resource) / cost[resource]) / cost.size()
		return share

var definition: MegaprojectDef
## Where the player put it, or where a road begins.
var position: Vector2i
## Where a road leads. The same as [member position] for everything else.
var end: Vector2i
var parts: Array[Part] = []


func _init(def: MegaprojectDef, start: Vector2i, target: Vector2i) -> void:
	definition = def
	position = start
	end = target


static func make_place(def: MegaprojectDef, at: Vector2i) -> MegaprojectSite:
	var site := MegaprojectSite.new(def, at, at)
	for part in def.parts:
		site._add_part(part.display_name, at + part.offset, part.cost)
	return site


## [param regions] are those on the way that have no road yet, and how many times the
## usual price each of them costs.
static func make_road(def: MegaprojectDef, from: Vector2i, to: Vector2i,
		regions: Dictionary[Vector2i, int]) -> MegaprojectSite:
	var site := MegaprojectSite.new(def, from, to)
	for region in regions:
		site._add_part("", region, Amounts.times(def.region_cost, regions[region]))
	return site


func is_finished() -> bool:
	return parts.all(func(part: Part) -> bool: return part.is_finished())


func get_progress() -> float:
	var share := 0.0
	for part in parts:
		share += part.get_progress() / parts.size()
	return share


## Where wagons go: to the front of a road, or to the middle of everything else.
func get_target() -> Vector2i:
	if definition.kind == MegaprojectDef.Kind.ROAD:
		for part in parts:
			if not part.is_finished():
				return part.region
	return position


func get_missing(resource: ResourceDef) -> float:
	var missing := 0.0
	for part in parts:
		missing += part.get_missing(resource)
	return missing


## How much of everything it still takes.
func get_all_missing() -> Dictionary[ResourceDef, float]:
	var missing: Dictionary[ResourceDef, float] = {}
	for part in parts:
		for resource in part.cost:
			var amount := part.get_missing(resource)
			if amount > 0.0:
				Amounts.add(missing, resource, amount)
	return missing


## Takes what the parts need, the first ones first, and returns how much that was.
func deliver(resource: ResourceDef, amount: float) -> float:
	var left := amount
	for part in parts:
		var taken := minf(left, part.get_missing(resource))
		if taken > 0.0:
			Amounts.add(part.delivered, resource, taken)
			left -= taken
	return amount - left


func to_save_data() -> Dictionary:
	return {"id": String(definition.id), "position": position, "end": end,
			"parts": parts.map(func(part: Part) -> Dictionary:
				return {"name": part.display_name, "region": part.region,
						"cost": Amounts.to_save_data(part.cost),
						"delivered": Amounts.to_save_data(part.delivered)})}


## Null if the megaproject no longer exists in the game. Its parts keep the prices they
## had when it was started.
static func from_save_data(data: Dictionary, catalog: Catalog) -> MegaprojectSite:
	var def: MegaprojectDef = catalog.megaprojects.get(StringName(data.id))
	if def == null:
		return null
	var site := MegaprojectSite.new(def, data.position, data.end)
	for saved: Dictionary in data.parts:
		site._add_part(saved.name, saved.region, Amounts.from_save_data(saved.cost, catalog))
		site.parts[-1].delivered = Amounts.from_save_data(saved.delivered, catalog)
	return site


func _add_part(part_name: String, region: Vector2i, cost: Dictionary[ResourceDef, float]) -> void:
	var part := Part.new()
	part.display_name = part_name
	part.region = region
	part.cost = cost
	parts.append(part)
