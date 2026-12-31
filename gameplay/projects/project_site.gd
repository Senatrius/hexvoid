class_name ProjectSite extends RefCounted
## One great project or wonder, being built or finished: where it stands and what has been
## delivered so far.

var definition: ProjectDef
## The settlement whose land it stands on, by [member Settlement.region].
var region: Vector2i
## The hex the player picked, or where the ruin lies.
var position: Vector2i
## The stage that is being built. As many as there are once it is finished.
var stage := 0
## For this stage only.
var delivered: Dictionary[ResourceDef, float] = {}


func _init(def: ProjectDef, in_region: Vector2i, at: Vector2i) -> void:
	definition = def
	region = in_region
	position = at


func get_hexes() -> Array[Vector2i]:
	return definition.get_hexes(position)


func is_finished() -> bool:
	return stage >= definition.stages.size()


## What the stage that is being built needs altogether.
func get_cost() -> Dictionary[ResourceDef, float]:
	return {} if is_finished() else definition.stages[stage].cost


## How much of something it still takes.
func get_missing(resource: ResourceDef) -> float:
	return maxf(get_cost().get(resource, 0.0) - delivered.get(resource, 0.0), 0.0)


## Takes what this stage still needs and returns how much that was. The last
## delivery of a stage starts the next one.
func deliver(resource: ResourceDef, amount: float) -> float:
	var taken := minf(amount, get_missing(resource))
	if taken <= 0.0:
		return 0.0
	Amounts.add(delivered, resource, taken)
	if get_cost().keys().all(func(needed: ResourceDef) -> bool:
			return get_missing(needed) <= Stockpile.CLOSE_ENOUGH):
		stage += 1
		delivered.clear()
	return taken


## How much of the whole project is done, from 0.0 to 1.0. Every stage counts the
## same, and so does every resource in it.
func get_progress() -> float:
	if is_finished():
		return 1.0
	var cost := get_cost()
	var share := 0.0
	for resource in cost:
		share += delivered.get(resource, 0.0) / cost[resource] / cost.size()
	return (stage + share) / definition.stages.size()


## Everything that went into it, earlier stages included.
func get_spent() -> Dictionary[ResourceDef, float]:
	var spent := delivered.duplicate()
	for done in definition.stages.slice(0, stage):
		Amounts.add_all(spent, done.cost)
	return spent


func to_save_data() -> Dictionary:
	return {"id": String(definition.id), "region": region, "position": position,
			"stage": stage, "delivered": Amounts.to_save_data(delivered)}


## Null if the project no longer exists in the game.
static func from_save_data(data: Dictionary, catalog: Catalog) -> ProjectSite:
	var def: ProjectDef = catalog.get_project(StringName(data.id))
	if def == null:
		return null
	var site := ProjectSite.new(def, data.get("region", World.HOME), data.position)
	site.stage = int(data.stage)
	site.delivered = Amounts.from_save_data(data.delivered, catalog)
	return site
