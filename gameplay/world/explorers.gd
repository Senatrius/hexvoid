class_name Explorers extends RefCounted
## A party that travels into the unknown and brings home what it finds. It goes from
## region to region, sees what lies around, looks into every place it passes and uses
## up its rations, faster where the land is harsh. It always keeps enough to get home,
## and goes on while the game is closed.
##
## The player says where to go and whether to look around further from there, before
## it leaves or at any time on the way.
##
## The world is passed in and never kept, so the two don't keep each other alive.

signal left
## Entered another region.
signal moved
## [param place] was reached and something taken from it.
signal found(place: PlaceDef)
signal returned(finds: Finds)

## What a party brings home.
class Finds:
	var goods: Dictionary[ResourceDef, float] = {}
	var relics: Array[PlaceDef] = []

	func is_empty() -> bool:
		return goods.is_empty() and relics.is_empty()

## How many are out. 0 while nobody is.
var count := 0
var home: Vector2i
var position: Vector2i
## The regions still ahead, the next one first.
var way: Array[Vector2i] = []
## Until they enter the next region.
var seconds_left := 0.0
var rations := 0.0
var most_rations := 0.0
var is_returning := false
## Whether they go on by themselves once they get where they were sent.
var looks_around := true
## How much they can still carry, in shares of a whole place.
var room := 0.0
var finds := Finds.new()

var _map: WorldMap
var _rules: ExplorerRules
var _world_rules: WorldRules
var _discoveries: Discoveries
var _scouting: Scouting
var _bonuses: Bonuses
var _modifiers: Modifiers


func _init(map: WorldMap, rules: ExplorerRules, world_rules: WorldRules,
		discoveries: Discoveries, scouting: Scouting, bonuses: Bonuses,
		modifiers: Modifiers) -> void:
	_map = map
	_rules = rules
	_world_rules = world_rules
	_discoveries = discoveries
	_scouting = scouting
	_bonuses = bonuses
	_modifiers = modifiers


func is_known() -> bool:
	return _rules.discovery != null and _discoveries.is_made(_rules.discovery) \
			and _scouting.is_gate_open()


func is_out() -> bool:
	return count > 0


# --- Planning ---

## How many rations everyone has when they leave.
func get_full_rations() -> float:
	return floorf(_rules.rations * _modifiers.get_factor(ModifierDef.Stat.RATIONS))


func get_cost(explorers: int) -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(
			Amounts.times(_rules.ration_cost, get_full_rations() * explorers))


## Rations it takes to go somewhere and on home from there, or -1 if there is no way.
## From where they are, or from [param from] if they haven't left yet.
func get_needed_rations(target: Vector2i, from: Vector2i) -> int:
	var start := position if is_out() else from
	var there := _map.get_travel_costs(start, _scouting.has_boats())
	var back := _get_costs_home(home if is_out() else from)
	return there[target] + back[target] if there.has(target) and back.has(target) else -1


func can_send(explorers: int, target: Vector2i, settlement: Settlement) -> bool:
	if not is_known() or is_out() or explorers <= 0 or explorers > _rules.most_explorers \
			or explorers > settlement.workforce.get_idle_count() \
			or target == settlement.region \
			or not settlement.storage.can_pay(get_cost(explorers)):
		return false
	var needed := get_needed_rations(target, settlement.region)
	return needed >= 0 and needed <= get_full_rations()


func send(explorers: int, target: Vector2i, settlement: Settlement) -> bool:
	if not can_send(explorers, target, settlement):
		return false
	settlement.storage.pay(get_cost(explorers))
	settlement.workforce.leave(explorers)
	count = explorers
	home = settlement.region
	position = home
	most_rations = get_full_rations()
	rations = most_rations
	room = explorers * _rules.carry_share
	finds = Finds.new()
	go_to(target)
	left.emit()
	return true


func can_go_to(target: Vector2i) -> bool:
	if not is_out() or target == position:
		return false
	var needed := get_needed_rations(target, home)
	return needed >= 0 and needed <= rations


## Changes where they are heading.
func go_to(target: Vector2i) -> bool:
	if not can_go_to(target):
		return false
	is_returning = false
	_set_way(_map.get_cheapest_way(position, target, _scouting.has_boats()))
	return true


func go_home() -> void:
	is_returning = true
	_set_way(_map.get_cheapest_way(position, home, _scouting.has_boats()))


# --- On the way ---

## Also for time away.
func tick(world: World, delta: float) -> void:
	var time := delta
	while is_out() and time > 0.0:
		if way.is_empty():
			_decide(world)
			continue
		var used := minf(time, seconds_left)
		time -= used
		seconds_left -= used
		if seconds_left <= 0.0:
			_enter(way.pop_front(), world)


## How far into the next step they are, from 0.0 to 1.0.
func get_step_progress() -> float:
	return 0.0 if way.is_empty() else clampf(1.0 - seconds_left / _get_seconds(way[0]), 0.0, 1.0)


func to_save_data() -> Dictionary:
	if not is_out():
		return {}
	return {"count": count, "home": home, "position": position, "way": way,
			"seconds_left": seconds_left, "rations": rations, "most_rations": most_rations,
			"is_returning": is_returning, "looks_around": looks_around, "room": room,
			"goods": Amounts.to_save_data(finds.goods),
			"relics": finds.relics.map(func(relic: PlaceDef) -> String: return String(relic.id))}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	if data.is_empty():
		return
	count = int(data.count)
	home = data.home
	position = data.position
	way.assign(data.way)
	seconds_left = data.seconds_left
	rations = data.rations
	most_rations = data.most_rations
	is_returning = data.is_returning
	looks_around = data.looks_around
	room = data.room
	finds.goods = Amounts.from_save_data(data.goods, catalog)
	for id: String in data.relics:
		if catalog.places.has(StringName(id)):
			finds.relics.append(catalog.places[StringName(id)])


## Relics that are home already count again after loading.
func give_all(relics: Array[PlaceDef]) -> void:
	for relic in relics:
		_give(relic)


# At the end of a way: home, back, or on to something new.
func _decide(world: World) -> void:
	if position == home and (is_returning or not looks_around):
		_arrive_home(world)
		return
	var next := _pick_next() if looks_around and not is_returning else RegionMap.NOWHERE
	if next != RegionMap.NOWHERE:
		_set_way(_map.get_cheapest_way(position, next, _scouting.has_boats()))
	elif position == home:
		_arrive_home(world)
	else:
		go_home()


# The nearest place nobody has emptied, or else land nobody has seen up close, as far
# from home as the rations allow. Only what leaves enough to get back.
func _pick_next() -> Vector2i:
	var there := _map.get_travel_costs(position, _scouting.has_boats())
	var back := _get_costs_home(home)
	var place := RegionMap.NOWHERE
	var land := RegionMap.NOWHERE
	for hex in there:
		if hex == position or there[hex] + back.get(hex, 1 << 30) > rations:
			continue
		var region := _map.get_region(hex)
		if _is_worth_a_visit(region):
			if place == RegionMap.NOWHERE or there[hex] < there[place]:
				place = hex
		elif not region.is_scouted and not region.kind.is_sea() \
				and (land == RegionMap.NOWHERE or back[hex] > back[land]):
			land = hex
	return land if place == RegionMap.NOWHERE else place


func _is_worth_a_visit(region: WorldRegion) -> bool:
	return region.has_finds() and (room > 0.0 or region.place.goods.is_empty())


func _enter(hex: Vector2i, world: World) -> void:
	position = hex
	rations -= _map.get_region(hex).kind.travel_cost
	var scouted := _map.scout_around(hex, _rules.scouted_along_way, _world_rules.sight)
	if scouted > 0:
		Amounts.add_all(finds.goods, Amounts.times(_world_rules.scout_reward, scouted))
	_look_into(_map.get_region(hex), world)
	if not way.is_empty():
		seconds_left = _get_seconds(way[0])
	moved.emit()


func _look_into(region: WorldRegion, world: World) -> void:
	if not _is_worth_a_visit(region):
		return
	var place := region.place
	if place.goods.is_empty():
		region.place_left = 0.0
	else:
		var share := minf(room, region.place_left)
		room -= share
		region.place_left -= share
		# Nobody comes back for the last crumb.
		if region.place_left < 0.01:
			region.place_left = 0.0
		var storage := world.get_settlement(home).storage
		for resource in place.goods:
			Amounts.add(finds.goods, resource, roundf(
					share * place.goods[resource] * storage.get_capacity(resource)))
	if place.is_relic():
		finds.relics.append(place)
	if place.uncovers > 0:
		_map.see_around(region.hex, place.uncovers)
	found.emit(place)


func _arrive_home(world: World) -> void:
	var settlement := world.get_settlement(home)
	if rations > 0.0:
		Amounts.add_all(finds.goods, Amounts.times(_rules.ration_cost, rations * count))
	settlement.workforce.join(count)
	# As it is, even if the stores can't hold it.
	settlement.storage.add_all(finds.goods)
	for relic in finds.relics:
		world.relics.append(relic)
		_give(relic)
	count = 0
	is_returning = false
	way = []
	returned.emit(finds)


func _give(relic: PlaceDef) -> void:
	_bonuses.set_source(Bonuses.Source.RELIC, relic.id, relic.modifiers)


func _set_way(regions: Array[Vector2i]) -> void:
	way = regions.slice(1)
	if not way.is_empty():
		seconds_left = _get_seconds(way[0])


func _get_seconds(hex: Vector2i) -> float:
	return _map.get_region(hex).kind.travel_cost * _rules.minutes_per_ration * 60.0 \
			/ _scouting.get_speed()


# What it costs to get home from everywhere. A way costs the same in both directions,
# except that going home ends there instead of where it started.
func _get_costs_home(to: Vector2i) -> Dictionary[Vector2i, int]:
	var costs := _map.get_travel_costs(to, _scouting.has_boats())
	var last := _map.get_region(to).kind.travel_cost
	for hex in costs:
		if hex != to:
			costs[hex] += last - _map.get_region(hex).kind.travel_cost
	return costs
