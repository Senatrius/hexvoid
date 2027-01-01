class_name RoadTrade extends RefCounted
## Between settlements that the World road joins, wagons without anything to do trade by
## themselves: from where there is plenty of something to where there is hardly any. One
## trip at a time, so the player can use them for something else at any moment.

## Settlements with less than this share of their stores get something.
const LOW := 0.3
## Those with more than this give something.
const HIGH := 0.6
const SECONDS_BETWEEN_LOOKS := 20.0

var is_on := true

var _map: WorldMap
var _trade: TradeRoutes
var _wares: Array[ResourceDef] = []
var _seconds := 0.0


func _init(map: WorldMap, trade: TradeRoutes, wares: Array[ResourceDef]) -> void:
	_map = map
	_trade = trade
	_wares = wares


## Whether any two settlements are joined.
func is_possible(world: World) -> bool:
	return world.settlements.filter(func(settlement: Settlement) -> bool:
		return _map.has_road(settlement.region)).size() > 1


func tick(world: World, delta: float) -> void:
	_seconds += delta
	if _seconds < SECONDS_BETWEEN_LOOKS:
		return
	_seconds = 0.0
	if is_on and _trade.is_known() and _trade.get_idle_wagons() > 0 and is_possible(world):
		_send_all(world)


func to_save_data() -> Dictionary:
	return {"is_on": is_on}


func load_save_data(data: Dictionary) -> void:
	is_on = data.get("is_on", true)


# The emptiest stores first, and goods that are used there before all others.
func _send_all(world: World) -> void:
	var needs: Array[Array] = []
	# The same for all settlements that are joined, and slow to find out in a large world.
	var joined: Dictionary[Vector2i, Dictionary] = {}
	for settlement in world.settlements:
		if not _map.has_road(settlement.region):
			continue
		for other in joined:
			if joined[other].has(settlement.region):
				joined[settlement.region] = joined[other]
				break
		if not joined.has(settlement.region):
			joined[settlement.region] = _map.get_joined(settlement.region)
		for resource in _wares:
			var share := _get_share(settlement, resource)
			if share < LOW and settlement.storage.known.has(resource.id):
				var is_used: bool = settlement.storage.used.get(resource.id, 0.0) > 0.0
				needs.append([share if is_used else share + 1.0, settlement, resource])
	needs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for need in needs:
		if _trade.get_idle_wagons() <= 0:
			return
		var giver := _find_giver(need[1], need[2], joined[need[1].region], world)
		if giver != null:
			_trade.send_once(giver.region, need[1].region, need[2], world)


func _find_giver(taker: Settlement, resource: ResourceDef, joined: Dictionary,
		world: World) -> Settlement:
	var best: Settlement = null
	var best_share := HIGH
	for settlement in world.settlements:
		if settlement != taker and joined.has(settlement.region) \
				and _get_share(settlement, resource) > best_share:
			best = settlement
			best_share = _get_share(settlement, resource)
	return best


static func _get_share(settlement: Settlement, resource: ResourceDef) -> float:
	return settlement.storage.get_amount(resource.id) \
			/ maxf(settlement.storage.get_capacity(resource), 1.0)
