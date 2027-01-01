class_name Megaprojects extends RefCounted
## What is built on the map of the world. One is worked on at a time; others that were
## started wait and keep everything. Every settlement with wagons for it sends goods, also
## while the game is closed.
##
## The world is passed in and never kept, so the two don't keep each other alive.

signal changed
signal part_finished(site: MegaprojectSite)
## Also for a road, once it joins enough settlements.
signal finished(definition: MegaprojectDef)

## Why something can't stand in a region.
enum Obstacle { NONE, UNKNOWN_LAND, SEA, TAKEN, NO_WAY, INLAND }

## Started and not finished, the one that is worked on first.
var sites: Array[MegaprojectSite] = []
## By region.
var lines: Dictionary[Vector2i, SupplyLine] = {}

var _map: WorldMap
var _rules: TradeRules
var _trade: TradeRoutes
var _wagons: Wagons
var _ways: WagonWays
var _scouting: Scouting
var _bonuses: Bonuses
var _callings: Callings
var _all: Array[MegaprojectDef] = []
# By what stands, where. A road is where it began.
var _finished: Dictionary[MegaprojectDef, Vector2i] = {}
var _wanted: Dictionary[ResourceDef, float] = {}


func _init(map: WorldMap, rules: TradeRules, trade: TradeRoutes, wagons: Wagons, ways: WagonWays,
		scouting: Scouting, bonuses: Bonuses, callings: Callings, all: Array[MegaprojectDef]) -> void:
	_map = map
	_rules = rules
	_trade = trade
	_wagons = wagons
	_ways = ways
	_scouting = scouting
	_bonuses = bonuses
	_callings = callings
	_all = all


# --- What there is ---

## It all depends on wagons.
func is_known() -> bool:
	return _trade.is_known() and not _all.is_empty()


func get_current() -> MegaprojectSite:
	return null if sites.is_empty() else sites[0]


func is_finished(definition: MegaprojectDef) -> bool:
	return _finished.has(definition)


## Whether they share stores and what they are good at.
func are_settlements_united() -> bool:
	return _finished.keys().any(func(definition: MegaprojectDef) -> bool:
		return definition.unites_settlements)


func get_finished() -> Dictionary[MegaprojectDef, Vector2i]:
	return _finished


## Those the player can think about now. A road never ends.
func get_available() -> Array[MegaprojectDef]:
	return _all.filter(func(definition: MegaprojectDef) -> bool:
		if not definition.needs.all(is_finished):
			return false
		return definition.kind == MegaprojectDef.Kind.ROAD or (not is_finished(definition)
				and not sites.any(func(site: MegaprojectSite) -> bool:
					return site.definition == definition)))


## Settlements that a road joins with the one in [param region], itself included.
func count_joined(region: Vector2i, world: World) -> int:
	var joined := _map.get_joined(region)
	return world.settlements.filter(func(settlement: Settlement) -> bool:
		return joined.has(settlement.region)).size()


## The line of a settlement. There is one for each.
func get_line(region: Vector2i) -> SupplyLine:
	if not lines.has(region):
		lines[region] = SupplyLine.new(region, _wanted)
	return lines[region]


# --- Starting ---

func get_obstacle(definition: MegaprojectDef, at: Vector2i, world: World) -> Obstacle:
	for hex in definition.get_regions(at):
		var region := _map.get_region(hex)
		if region == null or not region.is_scouted:
			return Obstacle.UNKNOWN_LAND
		if region.kind.is_sea():
			return Obstacle.SEA
		# What is there would be gone for good.
		if _map.built_over.has(hex) or world.get_settlement(hex) != null \
				or world.outposts.get_at(hex) != null or world.expeditions.is_heading_for(hex) \
				or region.has_finds() or region.wonder != null or region.get_delve() != null:
			return Obstacle.TAKEN
	if definition.only_by_sea and not definition.get_regions(at).any(_map.is_by_sea):
		return Obstacle.INLAND
	return Obstacle.NO_WAY if _ways.get_way(world.current.region, at).is_empty() \
			else Obstacle.NONE


func can_start(definition: MegaprojectDef, at: Vector2i, world: World) -> bool:
	return is_known() and definition.kind == MegaprojectDef.Kind.PLACE \
			and get_available().has(definition) \
			and get_obstacle(definition, at, world) == Obstacle.NONE


func start(definition: MegaprojectDef, at: Vector2i, world: World) -> bool:
	if not can_start(definition, at, world):
		return false
	_begin(MegaprojectSite.make_place(definition, at))
	return true


## Regions between two settlements that still need a road, with how many times the
## usual price each costs. Uses the road there is as far as it can. Empty if there is no
## way, or nothing left to do.
func plan_road(definition: MegaprojectDef, from: Vector2i,
		to: Vector2i) -> Dictionary[Vector2i, int]:
	var plan: Dictionary[Vector2i, int] = {}
	if from == to or _map.get_joined(from).has(to):
		return plan
	var way := _map.get_road_way(from, to, _scouting.has_boats(), definition.sea_factor)
	# A settlement that a road passes still has to be joined, so its own region counts.
	var is_passed := not way.is_empty() and way.slice(1, -1).all(
			func(hex: Vector2i) -> bool: return _map.has_road(hex))
	for hex in way if is_passed else way.slice(1, -1):
		if not _map.has_road(hex):
			plan[hex] = _map.get_road_price(hex, definition.sea_factor)
	return plan


func can_start_road(definition: MegaprojectDef, from: Vector2i, to: Vector2i,
		world: World) -> bool:
	return is_known() and definition.kind == MegaprojectDef.Kind.ROAD \
			and world.get_settlement(from) != null and world.get_settlement(to) != null \
			and not sites.any(func(site: MegaprojectSite) -> bool:
				return site.definition == definition and site.position in [from, to] \
						and site.end in [from, to]) \
			and not plan_road(definition, from, to).is_empty()


func start_road(definition: MegaprojectDef, from: Vector2i, to: Vector2i, world: World) -> bool:
	if not can_start_road(definition, from, to, world):
		return false
	_begin(MegaprojectSite.make_road(definition, from, to, plan_road(definition, from, to)))
	return true


## Goes on with one that waits. What was delivered for the other stays there.
func work_on(site: MegaprojectSite) -> void:
	if sites.has(site):
		sites.erase(site)
		sites.push_front(site)
		_work_out_wanted()
		changed.emit()


# --- Supplies ---

func add_wagon(line: SupplyLine) -> bool:
	if _trade.get_free_wagons() <= 0 and line.wagons >= line.wagons_out:
		return false
	line.wagons += 1
	_wagons.supplying = count_wagons()
	_work_out_wanted()
	return true


func remove_wagon(line: SupplyLine) -> bool:
	if line.wagons <= 0:
		return false
	line.wagons -= 1
	_wagons.supplying = count_wagons()
	_work_out_wanted()
	return true


func count_wagons() -> int:
	var count := 0
	for line: SupplyLine in lines.values():
		count += maxi(line.wagons, line.wagons_out)
	return count


## One way, from a settlement to where its goods go now. INF if they can't get there.
func get_seconds(region: Vector2i) -> float:
	var way: Array[Vector2i] = []
	if get_current() != null:
		way = _ways.get_way(region, get_current().get_target())
	return INF if way.is_empty() else _ways.get_seconds(way, _rules.minutes_per_region)


## Whether anything goes on while the game is closed.
func is_running() -> bool:
	return not sites.is_empty() and lines.values().any(
			func(line: SupplyLine) -> bool: return line.is_active())


## Also for time away.
func tick(world: World, delta: float) -> void:
	if sites.is_empty() and count_wagons() == 0:
		return
	_work_out_wanted()
	for line: SupplyLine in lines.values():
		_tick_line(line, world, delta)
	_wagons.supplying = count_wagons()


# --- Saving ---

func to_save_data() -> Dictionary:
	var stands := {}
	for definition in _finished:
		stands[String(definition.id)] = _finished[definition]
	return {"sites": sites.map(func(site: MegaprojectSite) -> Dictionary:
				return site.to_save_data()),
			"finished": stands, "paved": _map.paved.keys(),
			"lines": lines.values().map(func(line: SupplyLine) -> Dictionary:
				return line.to_save_data())}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for hex: Vector2i in data.get("paved", []):
		_map.paved[hex] = true
	for saved: Dictionary in data.get("sites", []):
		var site := MegaprojectSite.from_save_data(saved, catalog)
		if site != null:
			sites.append(site)
			_cover(site.definition, site.position)
			_give(site.definition, site)
	var stands: Dictionary = data.get("finished", {})
	for id: String in stands:
		var definition: MegaprojectDef = catalog.megaprojects.get(StringName(id))
		if definition != null:
			_finished[definition] = stands[id]
			_cover(definition, stands[id])
			_give(definition, null)
			_change_rules(definition)
	for saved: Dictionary in data.get("lines", []):
		get_line(saved.region).load_save_data(saved, _map, catalog)
	_wagons.supplying = count_wagons()
	_work_out_wanted()


func _begin(site: MegaprojectSite) -> void:
	_cover(site.definition, site.position)
	sites.push_front(site)
	_work_out_wanted()
	changed.emit()


func _cover(definition: MegaprojectDef, at: Vector2i) -> void:
	for hex in definition.get_regions(at):
		_map.built_over[hex] = true
		# In worlds that got delves after this was built.
		if _map.get_region(hex) != null and _map.get_region(hex).get_delve() != null:
			_map.get_region(hex).place = null


# What the site still needs, without what is in yards or on the way already.
func _work_out_wanted() -> void:
	_wanted.clear()
	if sites.is_empty():
		return
	_wanted.assign(get_current().get_all_missing())
	for line: SupplyLine in lines.values():
		if line.is_active():
			for goods: Dictionary in [line.yard, line.cargo]:
				for resource: ResourceDef in goods:
					if _wanted.has(resource):
						_wanted[resource] = maxf(_wanted[resource] - goods[resource], 0.0)


# Goes on until the time is used up, which can be several trips after a break.
func _tick_line(line: SupplyLine, world: World, delta: float) -> void:
	var left := delta
	while left > 0.0:
		if line.journey == null and not _leave(line, world):
			return
		var used := minf(left, line.journey.seconds_left)
		left -= used
		if not line.journey.tick(used):
			return
		_arrive(line, world)


func _leave(line: SupplyLine, world: World) -> bool:
	if line.wagons <= 0 or sites.is_empty():
		return false
	var storage := world.get_settlement(line.region).storage
	var packed := _pack(line, storage)
	if packed.is_empty():
		return false
	var way := _ways.get_way(line.region, get_current().get_target())
	if way.size() < 2:
		return false
	for resource in packed:
		var from_yard := minf(packed[resource], line.yard.get(resource, 0.0))
		if from_yard > 0.0:
			Amounts.take(line.yard, resource, from_yard)
		if packed[resource] > from_yard:
			storage.pay({resource: packed[resource] - from_yard})
	line.cargo = packed
	line.wagons_out = line.wagons
	line.is_returning = false
	line.journey = Journey.new(way, _ways.get_seconds(way, _rules.minutes_per_region))
	return true


# Each wagon takes one kind of goods: always the one there are most loads of. Nothing if
# it isn't worth the trip yet.
func _pack(line: SupplyLine, storage: CampStorage) -> Dictionary[ResourceDef, float]:
	var ready: Dictionary[ResourceDef, float] = {}
	for resource: ResourceDef in get_current().get_all_missing():
		var spare := 0.0 if line.kept_share >= 1.0 else maxf(storage.get_amount(resource.id)
				- line.kept_share * storage.get_capacity(resource), 0.0)
		var amount := minf(line.yard.get(resource, 0.0) + spare, _get_needed(resource))
		if amount > 0.0:
			ready[resource] = amount
	var packed: Dictionary[ResourceDef, float] = {}
	var loads := 0.0
	for i in line.wagons:
		var best: ResourceDef = null
		var best_share := Stockpile.CLOSE_ENOUGH
		for resource in ready:
			var share := ready[resource] / _wagons.get_load(resource)
			if share > best_share:
				best = resource
				best_share = share
		if best == null:
			break
		var taken := minf(ready[best], _wagons.get_load(best))
		Amounts.add(packed, best, taken)
		ready[best] -= taken
		loads += minf(best_share, 1.0)
	var is_all := packed.keys().all(func(resource: ResourceDef) -> bool:
		return packed[resource] >= _get_needed(resource) - Stockpile.CLOSE_ENOUGH)
	if not is_all and loads < line.wagons * _rules.least_load:
		packed.clear()
	return packed


# What no wagon is bringing yet, whatever lies in the yards.
func _get_needed(resource: ResourceDef) -> float:
	var needed := get_current().get_missing(resource)
	for line: SupplyLine in lines.values():
		if not line.is_returning:
			needed -= line.cargo.get(resource, 0.0)
	return maxf(needed, 0.0)


func _arrive(line: SupplyLine, world: World) -> void:
	if line.is_returning:
		line.journey = null
		line.is_returning = false
		line.wagons_out = 0
		Amounts.add_all(line.yard, line.cargo)
		line.cargo.clear()
		return
	# What nobody needs there any more goes back to the yard.
	var site := get_current()
	if site != null:
		var done := _count_finished(site)
		for resource: ResourceDef in line.cargo.keys():
			var taken := site.deliver(resource, line.cargo[resource])
			if taken > 0.0:
				Amounts.take(line.cargo, resource, taken)
		if _count_finished(site) > done:
			_on_part_finished(site, world)
	var way := line.journey.way.duplicate()
	way.reverse()
	line.is_returning = true
	line.journey = Journey.new(way, _ways.get_seconds(way, _rules.minutes_per_region))


static func _count_finished(site: MegaprojectSite) -> int:
	return site.parts.filter(func(part: MegaprojectSite.Part) -> bool:
		return part.is_finished()).size()


func _on_part_finished(site: MegaprojectSite, world: World) -> void:
	var is_road := site.definition.kind == MegaprojectDef.Kind.ROAD
	if is_road:
		# A settlement is part of the road once it leads there.
		_map.paved[site.position] = true
		for part in site.parts:
			if part.is_finished():
				_map.paved[part.region] = true
	if site.is_finished():
		sites.erase(site)
		if is_road:
			_map.paved[site.end] = true
		if not is_finished(site.definition) and (not is_road or count_joined(
				site.end, world) >= site.definition.settlements_to_join):
			_finished[site.definition] = site.position
			_give(site.definition, null)
			_change_rules(site.definition)
			if site.definition.reveals_world:
				_map.scout_all()
			finished.emit(site.definition)
		_return_unneeded(world)
	else:
		_give(site.definition, site)
	_work_out_wanted()
	part_finished.emit(site)
	changed.emit()


# What lies in yards for nothing goes back into the stores, as far as it fits.
func _return_unneeded(world: World) -> void:
	for line: SupplyLine in lines.values():
		for resource: ResourceDef in line.yard.keys():
			if sites.any(func(site: MegaprojectSite) -> bool:
					return site.get_missing(resource) > 0.0):
				continue
			var storage := world.get_settlement(line.region).storage
			var fitting := minf(line.yard[resource],
					storage.get_capacity(resource) - storage.get_amount(resource.id))
			if fitting > 0.0:
				storage.store(resource, fitting)
				Amounts.take(line.yard, resource, fitting)


func _change_rules(definition: MegaprojectDef) -> void:
	_map.are_waters_open = _map.are_waters_open or definition.opens_waters
	_callings.are_shared = _callings.are_shared or definition.unites_settlements


# What its finished parts give, and what the whole gives once nothing is left to do.
func _give(definition: MegaprojectDef, site: MegaprojectSite) -> void:
	var modifiers: Array[ModifierDef] = []
	for i in definition.parts.size():
		if site == null or site.parts[i].is_finished():
			modifiers.append_array(definition.parts[i].modifiers)
	if site == null:
		modifiers.append_array(definition.modifiers)
	if not modifiers.is_empty():
		_bonuses.set_source(Bonuses.Source.MEGAPROJECT, definition.id, modifiers)
