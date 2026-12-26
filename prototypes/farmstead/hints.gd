class_name Hints extends RefCounted
## The one line that tells a new player what to do next.

const REBUILDING := "Pick a building on green land to rebuild. Point at any building to see the cost."


static func get_hint(world: World, placing: DataDef) -> String:
	if placing != null:
		return "Pick a green hex for the %s. %sRight-click cancels." % [
				placing.display_name.to_lower(),
				"Orange marks what its workers can reach. " if placing is BuildingDef
				and placing.gathering != null else ""]
	var opening := _get_opening_hint(world) if world.current.region == World.HOME \
			else _get_settler_hint(world.current)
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
static func _get_settler_hint(settlement: Settlement) -> String:
	return "" if not settlement.buildings.get_workplaces().is_empty() \
			else "Your settlers have arrived. Give them work: a farmstead, a lumber yard, hunters " \
			+ "or fishers, whatever this land allows. The World button leads back home."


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
	return "The land is yours. Click fields and bright trees to speed them up."
