class_name Explorers extends RefCounted
## A party that travels into the unknown and brings home what it finds. It goes from
## region to region, sees what lies around, looks into every place it passes and uses
## up its rations, faster where the land is harsh. It always keeps enough to get home,
## and goes on while the game is closed.
##
## Guarded places have to be fought for. The party fights by itself wherever it is sure
## to win. Where it isn't, it stays away, or waits for the player if it was sent there.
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
## They stand before guards they may not beat, and wait for the player to decide.
signal waiting_began(region: WorldRegion)
signal fight_began(region: WorldRegion)
signal fight_ended(region: WorldRegion, is_won: bool)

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
## Weapons they carry and armour they wear.
var arms: Dictionary[ResourceDef, float] = {}
## From 1.0 down. Hurt explorers are weaker.
var health := 1.0
## Null unless they are in one.
var fight: Fight
var is_waiting := false
## Rations they were given at outposts. Those aren't theirs to take home.
var given_rations := 0.0

var _map: WorldMap
var _rules: ExplorerRules
var _world_rules: WorldRules
var _discoveries: Discoveries
var _scouting: Scouting
var _outposts: Outposts
var _bonuses: Bonuses
var _modifiers: Modifiers
# Weapons, then armour. Everyone takes one of each, the best first.
var _gear: Array[Array] = []


func _init(map: WorldMap, rules: ExplorerRules, world_rules: WorldRules,
		discoveries: Discoveries, scouting: Scouting, outposts: Outposts, bonuses: Bonuses,
		modifiers: Modifiers, gear: Array[Array]) -> void:
	_map = map
	_rules = rules
	_world_rules = world_rules
	_discoveries = discoveries
	_scouting = scouting
	_outposts = outposts
	_bonuses = bonuses
	_modifiers = modifiers
	_gear = gear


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


## The best weapons and armour there are for so many people. They bring them back.
func pick_arms(explorers: int, storage: CampStorage) -> Dictionary[ResourceDef, float]:
	var picked: Dictionary[ResourceDef, float] = {}
	for kind: Array[ResourceDef] in _gear:
		var without := float(explorers)
		for item in kind:
			var taken := minf(without, floorf(storage.get_amount(item.id)))
			if taken > 0.0:
				picked[item] = taken
				without -= taken
	return picked


## Compared to one unarmed explorer.
func get_strength(explorers: int, with_arms: Dictionary[ResourceDef, float]) -> float:
	var strength := float(explorers)
	for item in with_arms:
		var gain := item.armour_strength if item.is_armour() else item.arms_strength - 1.0
		strength += with_arms[item] * gain
	return strength * _modifiers.get_factor(ModifierDef.Stat.STRENGTH)


## Of those who are out, as they are now.
func get_party_strength() -> float:
	return get_strength(count, arms) * health


## Rations it takes to go somewhere and on from there to where they are safe, at home
## or at an outpost they can get home from. -1 if there is no way.
## From where they are, or from [param from] if they haven't left yet.
func get_needed_rations(target: Vector2i, from: Vector2i) -> int:
	var start := position if is_out() else from
	var there := _map.get_travel_costs(start, _scouting.has_boats())
	var back := _get_costs_to_safety(home if is_out() else from,
			most_rations if is_out() else get_full_rations())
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
	arms = pick_arms(explorers, settlement.storage)
	settlement.storage.pay(arms)
	health = 1.0
	count = explorers
	home = settlement.region
	position = home
	most_rations = get_full_rations()
	rations = most_rations
	given_rations = 0.0
	room = explorers * _rules.carry_share
	finds = Finds.new()
	go_to(target)
	left.emit()
	return true


func can_go_to(target: Vector2i) -> bool:
	if not is_out() or target == position or fight != null:
		return false
	var needed := get_needed_rations(target, home)
	return needed >= 0 and needed <= rations


## Changes where they are heading.
func go_to(target: Vector2i) -> bool:
	if not can_go_to(target):
		return false
	is_returning = false
	is_waiting = false
	_set_way(_map.get_cheapest_way(position, target, _scouting.has_boats()))
	return true


func go_home() -> void:
	if fight != null:
		return
	is_returning = true
	is_waiting = false
	_set_way(_get_way_home())


## Fights the guards they are waiting for, however it may end.
func attack() -> void:
	if is_waiting:
		_begin_fight(_map.get_region(position))


# --- On the way ---

## Also for time away.
func tick(world: World, delta: float) -> void:
	var time := delta
	while is_out() and time > 0.0 and not is_waiting:
		if fight != null:
			time = fight.tick(time)
			if fight.is_over():
				_end_fight(world)
			continue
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
			"given_rations": given_rations,
			"is_returning": is_returning, "looks_around": looks_around, "room": room,
			"health": health, "is_waiting": is_waiting,
			"arms": Amounts.to_save_data(arms),
			"fight": {} if fight == null else fight.to_save_data(),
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
	given_rations = data.get("given_rations", 0.0)
	is_returning = data.is_returning
	looks_around = data.looks_around
	room = data.room
	# Before there were guards, nobody had to fight.
	health = data.get("health", 1.0)
	# Without guards, if that kind no longer exists in the game, there is no fight.
	var is_guarded := _map.get_region(position).guard != null
	is_waiting = is_guarded and data.get("is_waiting", false)
	arms = Amounts.from_save_data(data.get("arms", {}), catalog)
	if is_guarded and not data.get("fight", {}).is_empty():
		fight = Fight.from_save_data(data.fight)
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
	var back := _get_costs_to_safety(home, most_rations)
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
	return region.has_finds() and (room > 0.0 or region.place.goods.is_empty()) \
			and (region.guard == null or _is_sure_to_beat(region))


func _is_sure_to_beat(region: WorldRegion) -> bool:
	return Fight.get_odds(get_party_strength(), region.guard_strength) == Fight.Odds.SURE


func _enter(hex: Vector2i, world: World) -> void:
	position = hex
	rations -= _map.get_region(hex).kind.travel_cost
	health = minf(health + _rules.healing, 1.0)
	_rest(hex)
	var scouted := _map.scout_around(hex, _rules.scouted_along_way, _world_rules.sight)
	if scouted > 0:
		Amounts.add_all(finds.goods, Amounts.times(_world_rules.scout_reward, scouted))
	if not way.is_empty():
		seconds_left = _get_seconds(way[0])
	_reach(_map.get_region(hex), world)
	moved.emit()


# At an outpost they get all the food they can carry.
func _rest(hex: Vector2i) -> void:
	var outpost := _outposts.get_at(hex)
	if outpost != null and outpost.is_built:
		given_rations += most_rations - rations
		rations = most_rations


# What is guarded has to be fought for first.
func _reach(region: WorldRegion, world: World) -> void:
	if region.guard == null or not region.has_finds():
		_look_into(region, world)
	elif _is_worth_a_visit(region):
		_begin_fight(region)
	elif way.is_empty() and not is_returning:
		is_waiting = true
		waiting_began.emit(region)


func _begin_fight(region: WorldRegion) -> void:
	is_waiting = false
	fight = Fight.new(get_party_strength(), region.guard_strength)
	fight_began.emit(region)


# Nobody dies. Those who lose go home, but the guards never get over it completely.
func _end_fight(world: World) -> void:
	var region := _map.get_region(position)
	var is_won := fight.is_won()
	health *= clampf(fight.party_health, 0.0, 1.0)
	if is_won:
		region.guard = null
		region.guard_strength = 0.0
	else:
		region.guard_strength *= 1.0 - _rules.weakened_by \
				* clampf(1.0 - fight.guard_health, 0.0, 1.0)
	fight = null
	fight_ended.emit(region, is_won)
	if is_won:
		_look_into(region, world)
	else:
		go_home()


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
	var own_rations := rations - given_rations
	if own_rations > 0.0:
		Amounts.add_all(finds.goods, Amounts.times(_rules.ration_cost, own_rations * count))
	settlement.workforce.join(count)
	# As it is, even if the stores can't hold it.
	settlement.storage.add_all(finds.goods)
	settlement.storage.add_all(arms)
	arms = {}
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


# Straight home if the rations last, or else by way of the nearest outpost.
func _get_way_home() -> Array[Vector2i]:
	var has_boats := _scouting.has_boats()
	if _get_costs_home(home)[position] > rations:
		var there := _map.get_travel_costs(position, has_boats)
		var stop := RegionMap.NOWHERE
		for hex in _get_stops(home, most_rations):
			if there.has(hex) and there[hex] <= rations \
					and (stop == RegionMap.NOWHERE or there[hex] < there[stop]):
				stop = hex
		if stop != RegionMap.NOWHERE:
			var way_there := _map.get_cheapest_way(position, stop, has_boats)
			way_there.append_array(_map.get_cheapest_way(stop, home, has_boats).slice(1))
			return way_there
	return _map.get_cheapest_way(position, home, has_boats)


# Outposts from where full rations are enough to get home.
func _get_stops(to: Vector2i, full: float) -> Array[Vector2i]:
	var stops: Array[Vector2i] = []
	var costs := _get_costs_home(to)
	for outpost in _outposts.get_built():
		if costs.get(outpost.hex, INF) <= full:
			stops.append(outpost.hex)
	return stops


# What it costs from everywhere to get home or to an outpost on the way, whatever is nearer.
func _get_costs_to_safety(to: Vector2i, full: float) -> Dictionary[Vector2i, int]:
	var costs := _get_costs_home(to)
	for stop in _get_stops(to, full):
		var costs_there := _get_costs_home(stop)
		for hex in costs_there:
			costs[hex] = mini(costs.get(hex, costs_there[hex]), costs_there[hex])
	return costs


# What it costs to get home from everywhere. A way costs the same in both directions,
# except that going home ends there instead of where it started.
func _get_costs_home(to: Vector2i) -> Dictionary[Vector2i, int]:
	var costs := _map.get_travel_costs(to, _scouting.has_boats())
	var last := _map.get_region(to).kind.travel_cost
	for hex in costs:
		if hex != to:
			costs[hex] += last - _map.get_region(hex).kind.travel_cost
	return costs
