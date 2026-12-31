class_name Hints extends RefCounted
## The one line that tells a new player what to do next.

const PICKING_TARGET := "Pick a building on green land to send the goods to. Right-click to cancel."
const REBUILDING := "Pick a building on green land to rebuild. Point at any building to see the cost."


static func get_hint(world: World, placing: DataDef) -> String:
	if placing != null:
		return "Pick a green hex for the %s. %sRight-click cancels." % [
				placing.display_name.to_lower(),
				"Orange marks what its workers can reach. " if placing is BuildingDef
				and placing.gathering != null else ""]
	var opening := _get_opening_hint(world) if world.current.region == World.HOME \
			else _get_settler_hint(world)
	if opening.is_empty():
		opening = _get_calling_hint(world)
	return _get_later_hint(world) if opening.is_empty() else opening


static func _get_opening_hint(world: World) -> String:
	var settlement := world.current
	var workplaces := settlement.buildings.get_workplaces()
	if workplaces.is_empty():
		for building: BuildingDef in world.catalog.buildings.values():
			if building.gathering != null and settlement.construction.can_afford(building):
				return "Enough for a %s. Build it near the field." \
						% building.display_name.to_lower()
		if settlement.construction.can_rebuild(settlement.buildings.center):
			return "Enough to improve your camp. Click it, then Rebuild on the right."
		return "An abandoned field lies near your camp. Click it to work the land."
	if settlement.workforce.count == 0:
		return "The field grows on its own now, but you still harvest it. Save up for a worker."
	if world.current.exploration.ruins_explored_count == 0:
		if settlement.workforce.get_idle_count() == settlement.workforce.count:
			return "Your worker is idle. Click the farmstead, then + on the right."
		return "Your worker can explore the ancient ruins. Click them."
	return ""


# Settlers know what to do, but not what this land allows.
static func _get_settler_hint(world: World) -> String:
	var settlement := world.current
	if world.callings.get_calling(settlement.region) == null \
			and not world.callings.get_choices(settlement.region).is_empty():
		return "What will people here live from? Click the camp and pick a calling on the right."
	return "" if not settlement.buildings.get_workplaces().is_empty() \
			else "Your settlers have arrived. Give them work: a farmstead, a lumber yard, hunters " \
			+ "or fishers, whatever this land allows. The World button leads back home."


# A calling is nothing without its workshop, and settlers may lack what that takes.
static func _get_calling_hint(world: World) -> String:
	var settlement := world.current
	var calling := world.callings.get_calling(settlement.region)
	if calling == null or calling.workshop == null \
			or not settlement.construction.is_known(calling.workshop) \
			or settlement.buildings.get_all().any(func(building: BuildingInstance) -> bool:
				return calling.workshop.leads_to(building.definition)):
		return ""
	return "%s need a %s: %s. Wagons from home can bring what is missing." % [
			calling.display_name, calling.workshop.display_name.to_lower(),
			CostText.cost(settlement.construction.prices.get_building_cost(calling.workshop))]


static func _get_later_hint(world: World) -> String:
	var settlement := world.current
	var missing := settlement.upkeep.get_missing()
	if not missing.is_empty():
		return "Your settlement lacks %s. Work is slower until there is enough." % ", ".join(
				missing.map(func(resource: ResourceDef) -> String:
					return CostText.resource_name(resource)))
	if world.discoveries.get_all().any(func(discovery: DiscoveryDef) -> bool:
			return world.discoveries.can_make(discovery, settlement.storage)):
		return "You know enough to make a discovery. Open Discoveries at the top."
	if settlement.workforce.get_idle_count() > 0:
		return "You have idle workers. Click a building and use + on the right to send them there."
	if settlement.buildings.get_homes().is_empty():
		return "The camp has little room. Homes make room for more workers; they need wood."
	if world.current.map.explored_caves.is_empty() and world.current.exploration.knows_caves() \
			and settlement.storage.is_known(world.current.exploration.get_cave_cost()):
		return "With tools, someone could explore the caves in the mountains. Build outward to find some."
	if not settlement.construction.get_rebuildable_hexes().is_empty():
		return "You can rebuild one of your buildings into something better."
	return _get_goal_hint(world)


# The discovery that is closest, and what it still takes.
static func _get_goal_hint(world: World) -> String:
	var storage := world.current.storage
	var goal: DiscoveryDef
	var most := -1.0
	for discovery in world.discoveries.get_all():
		if not world.discoveries.is_revealed(discovery) \
				or not world.discoveries.is_available(discovery):
			continue
		var share := _get_share(world.discoveries.get_cost(discovery), storage)
		if share > most:
			goal = discovery
			most = share
	if goal == null:
		return "The land is yours. Research and better buildings have no end%s." % (
				", and the World button shows what is still out there"
				if world.scouting.get_reach() > 0 else "")
	var cost := world.discoveries.get_cost(goal)
	var missing: Dictionary[ResourceDef, float] = {}
	var is_too_much := false
	for resource in cost:
		var lack := cost[resource] - storage.get_amount(resource.id)
		if lack > 0.0:
			missing[resource] = lack
		is_too_much = is_too_much or cost[resource] > storage.get_capacity(resource)
	return "Next discovery: %s. Still missing: %s.%s" % [goal.display_name,
			CostText.cost(missing), " That takes bigger stores." if is_too_much else ""]


# How much of the scarcest part is there.
static func _get_share(cost: Dictionary[ResourceDef, float], storage: CampStorage) -> float:
	var share := 1.0
	for resource in cost:
		share = minf(share, storage.get_amount(resource.id) / cost[resource])
	return share
