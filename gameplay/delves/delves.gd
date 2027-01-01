class_name Delves extends Party
## A party that goes down into a delve, floor by floor, and brings treasures home. It
## goes on while the game is closed. One at a time.
##
## On every floor they look around and fight whoever is there. They only go further down
## if they are sure to win, and rest when they are hurt. What they do then is up to the
## player: wait before a guardian that could just be beaten, or stay on the deepest floor
## they can hold until their food runs out.
##
## The world is passed in and never kept, so the two don't keep each other alive.

signal left
signal returned(finds: Finds)
signal waiting_began(guardian: GuardDef)
signal fight_ended(guard: GuardDef, is_won: bool)

enum Doing { NOTHING, TRAVELLING, SEARCHING, RESTING, FIGHTING, WAITING, GOING_HOME }

## What they bring home.
class Finds:
	var goods: Dictionary[ResourceDef, float] = {}
	var treasures: Array[TreasureDef] = []

	func is_empty() -> bool:
		return goods.is_empty() and treasures.is_empty()

## Share of their health that comes back with a rest, which takes a ration.
const HEALING := 0.35
## What is left of their finds after they were beaten.
const KEPT := 0.5

var home: Vector2i
## The region of the delve.
var target: Vector2i
## On the map of the world, or null while they are below.
var journey: Journey
var is_returning := false
## The floor they are on. 0 is the entrance.
var floor_number := 0
var seconds_left := 0.0
## For floors and rests. Those for the way are put aside.
var rations := 0.0
var supplies := 0.0
## Whether they stay on the deepest floor they can hold.
var holds := false
var finds := Finds.new()

var _map: WorldMap
var _rules: ExplorerRules
var _explorers: Explorers
var _scouting: Scouting
var _catalog: Catalog
var _random := RandomNumberGenerator.new()
# By region.
var _sites: Dictionary[Vector2i, DelveSite] = {}
var _is_resting := false
var _is_against_guardian := false


func _init(map: WorldMap, explorers: Explorers, scouting: Scouting, modifiers: Modifiers,
		catalog: Catalog) -> void:
	_map = map
	_rules = catalog.rules.explorers
	_explorers = explorers
	_scouting = scouting
	_modifiers = modifiers
	_catalog = catalog
	_gear = [catalog.get_weapons(), catalog.get_armour()]


## With weapons, explorers dare to go below.
func is_known(discoveries: Discoveries) -> bool:
	return _rules.delving_discovery != null and discoveries.is_made(_rules.delving_discovery) \
			and _explorers.is_known()


## Of a region that has a delve.
func get_site(hex: Vector2i) -> DelveSite:
	if not _sites.has(hex):
		_sites[hex] = DelveSite.new()
	return _sites[hex]


func get_start_floor(region: WorldRegion) -> int:
	return get_site(region.hex).camps * region.get_delve().guardian_every


## Of whoever the party would meet on a floor: a guardian only until it is beaten.
func get_strength_on(region: WorldRegion, number: int) -> float:
	var delve := region.get_delve()
	var is_guarded := _has_guardian(region, number)
	return delve.get_strength(number, is_guarded) \
			* (get_site(region.hex).guardian_left if is_guarded else 1.0)


# --- Planning ---

## Rations that are left for floors once those for the way there and back are put
## aside. Below zero if it is too far, and -1000 if there is no way.
func get_floor_rations(region: WorldRegion, from: Vector2i) -> float:
	var costs := _map.get_travel_costs(from, _scouting.has_boats())
	if not costs.has(region.hex):
		return -1000.0
	return _explorers.get_full_rations() - 2.0 * costs[region.hex]


## Food, and of the special supplies as much as there is.
func get_cost(people: int, region: WorldRegion, settlement: Settlement) \
		-> Dictionary[ResourceDef, float]:
	var cost := _explorers.get_cost(people)
	var supply := region.get_delve().supply
	if supply != null:
		var in_stock := settlement.storage.get_amount(supply.id)
		# What wears out on the way down comes on top of what everyone has on.
		if supply.is_gear():
			in_stock -= people
		var amount := minf(in_stock, get_wanted_supplies(people, region, settlement.region))
		if amount >= 1.0:
			cost[supply] = floorf(amount)
	return cost


func get_wanted_supplies(people: int, region: WorldRegion, from: Vector2i) -> float:
	return ceilf(people * maxf(get_floor_rations(region, from), 0.0)
			* region.get_delve().supply_per_floor)


func can_send(people: int, region: WorldRegion, world: World) -> bool:
	var settlement := world.current
	return is_known(world.discoveries) and not is_out() and region.get_delve() != null \
			and region.is_scouted and people > 0 and people <= _rules.most_explorers \
			and people <= settlement.workforce.get_idle_count() \
			and get_floor_rations(region, settlement.region) >= 1.0 \
			and settlement.storage.can_pay(get_cost(people, region, settlement))


func send(people: int, region: WorldRegion, world: World) -> bool:
	if not can_send(people, region, world):
		return false
	var settlement := world.current
	var cost := get_cost(people, region, settlement)
	settlement.storage.pay(cost)
	settlement.workforce.leave(people)
	arms = pick_arms(people, settlement.storage)
	settlement.storage.pay(arms)
	count = people
	health = 1.0
	home = settlement.region
	target = region.hex
	rations = get_floor_rations(region, home)
	supplies = cost.get(region.get_delve().supply, 0.0)
	finds = Finds.new()
	floor_number = 0
	is_returning = false
	journey = _make_journey()
	left.emit()
	return true


## Behind the last guardian that was beaten, from goods of the settlement on screen.
func can_build_camp(region: WorldRegion, world: World) -> bool:
	return has_room_for_camp(region) and world.current.storage.can_pay(get_camp_cost(region))


func has_room_for_camp(region: WorldRegion) -> bool:
	return get_site(region.hex).deepest > get_start_floor(region)


func get_camp_cost(region: WorldRegion) -> Dictionary[ResourceDef, float]:
	return region.get_delve().get_camp_cost(get_site(region.hex).camps)


func build_camp(region: WorldRegion, world: World) -> bool:
	if not can_build_camp(region, world):
		return false
	world.current.storage.pay(get_camp_cost(region))
	get_site(region.hex).camps += 1
	return true


# --- Below ---

func get_doing() -> Doing:
	if not is_out():
		return Doing.NOTHING
	if fight != null:
		return Doing.FIGHTING
	if is_waiting:
		return Doing.WAITING
	if journey != null:
		return Doing.GOING_HOME if is_returning else Doing.TRAVELLING
	return Doing.RESTING if _is_resting else Doing.SEARCHING


func get_party_strength() -> float:
	return super() * (1.0 if _has_supplies() else _get_delve().strength_without)


func get_opponent() -> GuardDef:
	if not is_out() or (fight == null and not is_waiting):
		return null
	return _get_delve().get_guard(floor_number, _is_against_guardian)


func get_opponent_strength() -> float:
	return fight.guard_strength if fight != null \
			else get_strength_on(_map.get_region(target), floor_number)


func needs_watching() -> bool:
	return _is_against_guardian


func attack() -> void:
	if is_waiting:
		_begin_fight()


## From below straight back up. On the way there they just turn round.
func go_home() -> void:
	if not is_out() or fight != null or is_returning:
		return
	is_waiting = false
	is_returning = true
	var seconds_gone := INF if journey == null else journey.seconds_total - journey.seconds_left
	journey = _make_journey()
	journey.way.reverse()
	journey.seconds_left = minf(journey.seconds_left, seconds_gone)


## Also for time away.
func tick(world: World, delta: float) -> void:
	var time := delta
	while is_out() and time > 0.0 and not is_waiting:
		if fight != null:
			time = fight.tick(time)
			if fight.is_over():
				_end_fight(world)
		elif journey != null:
			var used := minf(time, journey.seconds_left)
			time -= used
			if journey.tick(used):
				_end_journey(world)
		else:
			var used := minf(time, seconds_left)
			time -= used
			seconds_left -= used
			if seconds_left <= 0.0:
				_end_search()


func to_save_data() -> Dictionary:
	var sites := {}
	for hex in _sites:
		sites[hex] = _sites[hex].to_save_data()
	var data := {"sites": sites, "holds": holds}
	if is_out():
		data["party"] = {"count": count, "home": home, "target": target, "health": health,
				"journey": {} if journey == null else journey.to_save_data(),
				"is_returning": is_returning, "floor": floor_number, "seconds_left": seconds_left,
				"rations": rations, "supplies": supplies, "is_waiting": is_waiting,
				"is_resting": _is_resting, "is_against_guardian": _is_against_guardian,
				"arms": Amounts.to_save_data(arms),
				"fight": {} if fight == null else fight.to_save_data(),
				"goods": Amounts.to_save_data(finds.goods),
				"treasures": finds.treasures.map(func(treasure: TreasureDef) -> String:
					return String(treasure.id))}
	return data


func load_save_data(data: Dictionary) -> void:
	holds = data.get("holds", false)
	for hex: Vector2i in data.get("sites", {}):
		_sites[hex] = DelveSite.from_save_data(data.sites[hex])
	if not data.has("party") or _map.get_region(data.party.target).get_delve() == null:
		return
	var party: Dictionary = data.party
	count = int(party.count)
	home = party.home
	target = party.target
	health = party.health
	is_returning = party.is_returning
	if not party.journey.is_empty():
		journey = Journey.from_save_data(party.journey, _map)
	floor_number = int(party.floor)
	seconds_left = party.seconds_left
	rations = party.rations
	supplies = party.supplies
	is_waiting = party.is_waiting
	_is_resting = party.is_resting
	_is_against_guardian = party.is_against_guardian
	arms = Amounts.from_save_data(party.arms, _catalog)
	if not party.fight.is_empty():
		fight = Fight.from_save_data(party.fight)
	finds.goods = Amounts.from_save_data(party.goods, _catalog)
	for id: String in party.treasures:
		if _catalog.treasures.has(StringName(id)):
			finds.treasures.append(_catalog.treasures[StringName(id)])


func _get_delve() -> DelveDef:
	return _map.get_region(target).get_delve()


func _has_guardian(region: WorldRegion, number: int) -> bool:
	return region.get_delve().is_guardian_on(number) and number > get_site(region.hex).deepest


func _has_supplies() -> bool:
	var delve := _get_delve()
	return delve.supply == null or supplies >= count * delve.supply_per_floor


# At the start of every floor and after every rest.
func _decide() -> void:
	var next := floor_number + 1
	if rations < 1.0:
		go_home()
	elif _is_sure_to_win(next):
		_enter(next)
	elif health < 1.0 - Stockpile.CLOSE_ENOUGH:
		_rest()
	elif holds and floor_number > 0 and _is_sure_to_win(floor_number):
		_enter(floor_number)
	elif not holds and _get_odds(next) == Fight.Odds.CLOSE:
		_enter(next)
	else:
		go_home()


func _get_odds(number: int) -> Fight.Odds:
	return Fight.get_odds(get_party_strength(), get_strength_on(_map.get_region(target), number))


func _is_sure_to_win(number: int) -> bool:
	return _get_odds(number) == Fight.Odds.SURE


func _enter(number: int) -> void:
	floor_number = number
	_is_resting = false
	_is_against_guardian = _has_guardian(_map.get_region(target), number)
	rations -= 1.0
	seconds_left = _get_delve().minutes_per_floor * 60.0


func _rest() -> void:
	_is_resting = true
	rations -= 1.0
	seconds_left = _get_delve().minutes_per_floor * 60.0


func _end_search() -> void:
	if _is_resting:
		_is_resting = false
		health = minf(health + HEALING, 1.0)
		_decide()
	elif _is_sure_to_win(floor_number):
		_begin_fight()
	else:
		is_waiting = true
		waiting_began.emit(get_opponent())


func _begin_fight() -> void:
	is_waiting = false
	fight = Fight.new(get_party_strength(),
			get_strength_on(_map.get_region(target), floor_number))


# Nobody dies. Those who lose run home and drop part of what they found.
func _end_fight(world: World) -> void:
	var guard := get_opponent()
	var is_won := fight.is_won()
	var site := get_site(target)
	health *= clampf(fight.party_health, 0.0, 1.0)
	if not is_won and _is_against_guardian:
		site.guardian_left *= 1.0 - _rules.weakened_by * clampf(1.0 - fight.guard_health, 0.0, 1.0)
	fight = null
	supplies = maxf(supplies - count * _get_delve().supply_per_floor, 0.0)
	if is_won:
		_take_finds(world)
		_decide()
	else:
		finds.goods = Amounts.times(finds.goods, KEPT)
		finds.treasures.resize(floori(finds.treasures.size() * KEPT))
		go_home()
	fight_ended.emit(guard, is_won)


func _take_finds(world: World) -> void:
	var delve := _get_delve()
	var site := get_site(target)
	var storage := world.get_settlement(home).storage
	for resource in delve.goods:
		Amounts.add(finds.goods, resource,
				roundf(delve.goods[resource] * storage.get_capacity(resource)))
	if _is_against_guardian:
		site.deepest = floor_number
		site.guardian_left = 1.0
		var unknown := delve.treasures.filter(func(treasure: TreasureDef) -> bool:
			return not world.treasures.has(treasure) and not finds.treasures.has(treasure))
		if unknown.is_empty():
			for i in delve.guardian_finds:
				finds.treasures.append(_pick(delve.treasures))
		else:
			finds.treasures.append(_pick(unknown))
	# New kinds are only found behind guardians, more of the same on every floor.
	var known := delve.treasures.filter(func(treasure: TreasureDef) -> bool:
		return world.treasures.has(treasure))
	if known.is_empty():
		return
	site.find_progress += delve.get_find_share(floor_number)
	while site.find_progress >= 1.0:
		site.find_progress -= 1.0
		finds.treasures.append(_pick(known))


func _pick(from: Array[TreasureDef]) -> TreasureDef:
	return from[_random.randi_range(0, from.size() - 1)]


func _make_journey() -> Journey:
	var way := _map.get_cheapest_way(home, target, _scouting.has_boats())
	# It can be right next to the settlement.
	if way.size() < 2:
		way = [home, target]
	var cost := _map.get_travel_costs(home, _scouting.has_boats()).get(target, 0) as int
	return Journey.new(way, maxf(cost * _rules.minutes_per_ration * 60.0
			/ _scouting.get_speed(), 1.0))


func _end_journey(world: World) -> void:
	journey = null
	if not is_returning:
		floor_number = get_start_floor(_map.get_region(target))
		_decide()
		return
	var settlement := world.get_settlement(home)
	settlement.workforce.join(count)
	# As it is, even if the stores can't hold it.
	if rations > 0.0:
		settlement.storage.add_all(Amounts.times(_rules.ration_cost, floorf(rations) * count))
	if supplies > 0.0:
		settlement.storage.add(_get_delve().supply.id, floorf(supplies))
	settlement.storage.add_all(arms)
	settlement.storage.add_all(finds.goods)
	for treasure in finds.treasures:
		world.treasures.add(treasure, world)
	arms = {}
	supplies = 0.0
	count = 0
	is_returning = false
	returned.emit(finds)
