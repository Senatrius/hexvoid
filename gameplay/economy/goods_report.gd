class_name GoodsReport extends RefCounted
## Everything there is to say about each kind of goods in the settlement the player looks
## at. Puts together what others know: [StockHistory], [Shortages] and [Stalls].

class Entry:
	var resource: ResourceDef
	var amount := 0.0
	var capacity := 0.0
	## Per minute, over the last few minutes.
	var comes_in := 0.0
	var used := 0.0
	## How much of it ever came in.
	var total := 0.0
	var worker_count := 0
	## Where people make it at the moment, and where they could.
	var makers: Array[BuildingInstance] = []
	## Workshops where someone works that needs it.
	var users: Array[BuildingInstance] = []
	## Or null.
	var shortage: Shortages.Shortage
	## Or null.
	var stall: Stalls.Stall

	func is_being_made() -> bool:
		return worker_count > 0 or comes_in > 0.0


## All goods that were ever here, in the order of the data.
static func make(world: World) -> Array[Entry]:
	var settlement := world.current
	var entries: Dictionary[ResourceDef, Entry] = {}
	for resource: ResourceDef in world.catalog.resources.values():
		if settlement.storage.stocked.has(resource.id):
			entries[resource] = _make_entry(resource, settlement)
	for building in settlement.buildings.get_workplaces():
		for resource in settlement.goods.get_products(building):
			if entries.has(resource):
				entries[resource].makers.append(building)
				entries[resource].worker_count += building.worker_count
		if building.worker_count > 0:
			for resource in settlement.goods.get_ingredients(building):
				if entries.has(resource):
					entries[resource].users.append(building)
	for shortage in Shortages.new(world, world.catalog.rules.workers).get_all():
		if entries.has(shortage.resource):
			entries[shortage.resource].shortage = shortage
	for stall in Stalls.new(world).get_all():
		if entries.has(stall.resource):
			entries[stall.resource].stall = stall
	return entries.values()


static func _make_entry(resource: ResourceDef, settlement: Settlement) -> Entry:
	var entry := Entry.new()
	entry.resource = resource
	entry.amount = settlement.storage.get_amount(resource.id)
	entry.capacity = settlement.storage.get_capacity(resource)
	entry.comes_in = settlement.history.get_recent(resource, StockHistory.Line.COMES_IN)
	entry.used = settlement.history.get_recent(resource, StockHistory.Line.USED)
	entry.total = settlement.storage.came.get(resource.id, 0.0)
	return entry
