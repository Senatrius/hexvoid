class_name WorldUnion extends RefCounted
## What the Capital changes: settlements that are joined share their stores, and what
## any kind of settlement is good at counts in all of them.

# What it all depended on when it was last worked out.
var _state: Array = []


## Cheap while nothing changes. Also has to run after loading.
func update(world: World) -> void:
	if not world.megaprojects.are_settlements_united():
		return
	var state := [world.settlements.size(), world.map.paved.size(),
			world.map.are_waters_open, world.callings.get_all_taken()]
	if state == _state:
		return
	_state = state
	_share_stores(world)
	_share_callings(world)


static func _share_stores(world: World) -> void:
	for settlement in world.settlements:
		var joined := world.map.get_joined(settlement.region)
		for other in world.settlements:
			if other != settlement and joined.has(other.region):
				SharedStores.join(settlement.storage, other.storage)
		# Stocks just jumped, which says nothing about what is used or made.
		settlement.trends.start_again()


static func _share_callings(world: World) -> void:
	var all: Array[CallingDef] = []
	for calling: CallingDef in world.callings.get_all_taken():
		if not all.has(calling):
			all.append(calling)
	for settlement in world.settlements:
		settlement.modifiers.set_shared_callings(all)
