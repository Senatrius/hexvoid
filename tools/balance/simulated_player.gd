class_name SimulatedPlayer extends RefCounted
## Plays like a sensible person, not like a perfect machine: looks at everything on
## offer, saves for what is worth it, buys one thing at a time and only clicks for a
## while. Uses the same rules as the real game and gets nothing for free.

signal bought(wish: Wish)

## People don't act every second.
const SECONDS_BETWEEN_PURCHASES := 4.0
const SECONDS_BETWEEN_PLANS := 20.0
## Later, a settlement needs less looking after.
const CALM_AFTER_SECONDS := 5.0 * 3600.0
const SECONDS_BETWEEN_CALM_PLANS := 60.0
## Clicks per second, and for how long someone keeps that up in the first session.
const CLICKS_PER_SECOND := 3.0
const CLICKING_SECONDS := 20.0 * 60.0
## What something new is worth compared with one more of the same, which is around 1.
## People play for the next unlock.
const NEW := 12.0
## Things that cost less than this share of the stock are bought on the side, even
## while saving for something big.
const SMALL_CHANGE := 0.1
## Wishes of at least this value, such as room or workers, may delay the next unlock.
const WORTH_A_DELAY := 3.0
## Below this part of a full store, food is what everything else waits for.
const HELD_UP_BELOW := 0.5
const SETTLERS := 2
const SCOUTING_DISTANCE := 4
const EXPLORERS := 8

var _world: World
var _settlement: Settlement
var _catalog: Catalog
var _sites: SitePicker
var _planner: WorkerPlanner
var _food: ResourceDef
var _field: TileDef
var _played := 0.0
var _clicks := 0.0
var _next_purchase := 0.0
var _next_plan := 0.0
# Something new costs more than the camp can hold, so it needs storehouses first.
var _is_kept_from_something_new := false
# Wishes that turned out to be impossible, such as no site, with when to try again.
var _given_up: Dictionary[String, float] = {}
## Things it doesn't look at, by wish id. Used while their price is being decided.
var held_back: Dictionary[String, bool] = {}


## [param played] is how many seconds went by before, for a game that goes on.
func _init(world: World, played := 0.0) -> void:
	_played = played
	_next_purchase = played
	_next_plan = played
	_world = world
	_settlement = world.current
	_catalog = world.catalog
	_field = _catalog.rules.exploration.starting_tile
	_food = _catalog.rules.travellers.currency
	_sites = SitePicker.new(world)
	_planner = WorkerPlanner.new(_settlement, _food)


func play(delta: float) -> void:
	_played += delta
	if _played < CLICKING_SECONDS:
		_click(delta)
	if _played >= _next_purchase:
		_next_purchase = _played + SECONDS_BETWEEN_PURCHASES
		_do_free_things()
		_buy_something()
	if _played >= _next_plan:
		_next_plan = _played + (SECONDS_BETWEEN_PLANS if _played < CALM_AFTER_SECONDS
				else SECONDS_BETWEEN_CALM_PLANS)
		_plan_workers()


## Everything it can see and doesn't have, the best first.
func get_wishes() -> Array[Wish]:
	var wishes: Array[Wish] = []
	_wish_for_people(wishes)
	_wish_for_buildings(wishes)
	_wish_for_knowledge(wishes)
	_wish_for_better_buildings(wishes)
	_wish_for_outposts(wishes)
	wishes = wishes.filter(func(wish: Wish) -> bool:
		return not held_back.has(wish.id) and _given_up.get(wish.id, 0.0) <= _played)
	_is_kept_from_something_new = wishes.any(func(wish: Wish) -> bool:
		return wish.value >= NEW and wish.cost.keys().any(func(resource: ResourceDef) -> bool:
			return wish.cost[resource] > _settlement.storage.get_capacity(resource)))
	var income := Income.new(_settlement)
	var scores: Dictionary[Wish, float] = {}
	for wish in wishes:
		scores[wish] = (income.get_minutes_until(wish.cost, _settlement.storage) + 1.0) / wish.value
	wishes.sort_custom(func(a: Wish, b: Wish) -> bool: return scores[a] < scores[b])
	return wishes


# --- Acting ---

# Clicks whatever is ripest: fields first, trees while wood is short.
func _click(delta: float) -> void:
	_clicks += delta * CLICKS_PER_SECOND
	while _clicks >= 1.0:
		_clicks -= 1.0
		var best := RegionMap.NOWHERE
		var most := -1.0
		for hex in _settlement.land.get_hexes(_field):
			var amount := _settlement.land.get_amount(_field, hex)
			if amount > most:
				best = hex
				most = amount
		if best != RegionMap.NOWHERE:
			_settlement.click(best)


func _do_free_things() -> void:
	for hex: Vector2i in _settlement.map.ruins.keys():
		_settlement.exploration.explore_ruins(hex, _settlement.workforce, _settlement.storage)
	for visit: Visit in _world.visits.get_visits_in(_settlement.region):
		var is_cheap := visit.wants.keys().all(func(resource: ResourceDef) -> bool:
			return visit.wants[resource] <= 0.3 * _settlement.storage.get_amount(resource.id))
		if is_cheap:
			_world.visits.accept(visit, _world)
	_watch_the_sky()
	_send_scouts()
	_send_settlers()
	_send_explorers()


# Not too far, but far enough to see something new, once there is food to spare.
func _send_scouts() -> void:
	if _world.scouting.target != null:
		return
	var targets := _world.scouting.get_targets(_settlement.region)
	var best := RegionMap.NOWHERE
	for hex in targets:
		if best == RegionMap.NOWHERE or absi(targets[hex] - SCOUTING_DISTANCE) \
				< absi(targets[best] - SCOUTING_DISTANCE):
			best = hex
	if best != RegionMap.NOWHERE:
		_world.scouting.send(_world.map.get_region(best), _settlement)


# Founds one more settlement, as soon as that is possible, with a bit of everything.
func _send_settlers() -> void:
	if _world.settlements.size() > 1 or not _world.expeditions.is_known() \
			or not _settlement.storage.can_pay(_catalog.rules.world.founding_cost):
		return
	var distances := _world.map.get_distances(
			_settlement.region, _world.scouting.has_boats())
	for hex in distances:
		var region := _world.map.get_region(hex)
		if region.is_scouted and not region.kind.is_sea() \
				and _world.expeditions.is_far_enough(region, _world) \
				and hex != _settlement.region:
			_call_back(SETTLERS)
			_world.expeditions.send(_make_plan(region), region, _world)
			return


# To the nearest place they can win, or else to look for one. From there they go on by
# themselves. Never makes a move in a fight, so it only wins what strength alone wins.
func _send_explorers() -> void:
	var explorers := _world.explorers
	if explorers.is_waiting:
		explorers.go_home()
	if not explorers.is_known() or explorers.is_out() \
			or not _settlement.storage.can_pay(explorers.get_cost(EXPLORERS)):
		return
	var strength := explorers.get_strength(
			EXPLORERS, explorers.pick_arms(EXPLORERS, _settlement.storage))
	var costs := _world.map.get_travel_costs(_settlement.region, _world.scouting.has_boats())
	var target := RegionMap.NOWHERE
	var is_place := false
	for hex in costs:
		var region := _world.map.get_region(hex)
		var has_place := region.has_finds() and (region.guard == null or not region.is_scouted
				or Fight.get_odds(strength, region.guard_strength) == Fight.Odds.SURE)
		if costs[hex] * 2 + 3 > explorers.get_full_rations() or hex == _settlement.region \
				or not (has_place or (not region.is_scouted and not region.kind.is_sea())) \
				or (is_place and not has_place):
			continue
		if target == RegionMap.NOWHERE or (has_place and not is_place) \
				or costs[hex] < costs[target]:
			target = hex
			is_place = has_place
	if target != RegionMap.NOWHERE:
		_call_back(EXPLORERS)
		explorers.send(EXPLORERS, target, _settlement)


func _make_plan(region: WorldRegion) -> ExpeditionPlan:
	var plan := ExpeditionPlan.new()
	# Those that make the most of this land come last.
	plan.calling = _world.callings.get_choices(region.hex).back()
	plan.workers = SETTLERS
	for id: StringName in [&"bread", &"wood", &"planks", &"brick", &"tools"]:
		plan.change_wagons(_catalog.resources[id], 1)
	return plan


# Usually everyone has work.
func _call_back(people: int) -> void:
	for building in _settlement.buildings.get_workplaces():
		while building.worker_count > 0 \
				and _settlement.workforce.get_idle_count() < people:
			_settlement.workforce.unassign(building)


# Starts whatever is on offer and brings everything it isn't saving for something new.
func _work_on_projects(wishes: Array[Wish]) -> void:
	var projects := _world.projects
	var storage := _settlement.storage
	if projects.current == null:
		var available := projects.get_available()
		# The way out first: more depends on it than on any other.
		available.sort_custom(func(a: ProjectDef, b: ProjectDef) -> bool:
			return a == _catalog.rules.world.gate and b != a)
		for project in available:
			var places := projects.get_places(project, _settlement)
			if not places.is_empty() and projects.start(project, places[0], _settlement):
				return
		return
	var saved: Dictionary[ResourceDef, float] = {}
	for unlock in _get_next_unlocks(wishes):
		Amounts.add_all(saved, unlock.cost)
	for resource: ResourceDef in projects.current.get_cost().keys():
		if projects.current == null:
			return
		var spare: float = storage.get_amount(resource.id) - saved.get(resource, 0.0)
		if spare > 0.0:
			storage.add(resource.id, -projects.deliver(projects.current, resource, spare))


# Looks up in time, but not at once.
func _watch_the_sky() -> void:
	if _world.sky.get_progress() > 0.5:
		_world.sky.catch_star(_world)
		for hex: Vector2i in _world.sky.pieces.keys().slice(0, 1):
			_world.sky.collect(hex, _world)


func _buy_something() -> void:
	var wishes := get_wishes()
	var unlocks := _get_next_unlocks(wishes)
	wishes = wishes.filter(func(wish: Wish) -> bool:
		return wish.value >= WORTH_A_DELAY or unlocks.all(_is_small_change.bind(wish)))
	if wishes.is_empty():
		return
	if _try(wishes[0]):
		return
	# Saving for that one, but small things that don't delay it are fine.
	for wish in wishes.slice(1):
		if _is_small_change(wishes[0], wish) and _try(wish):
			return


## Everything new that fits in the camp, the closest first. Levels and research must
## not eat up what is saved for it.
func _get_next_unlocks(wishes: Array[Wish]) -> Array[Wish]:
	var income := Income.new(_settlement)
	return wishes.filter(func(wish: Wish) -> bool:
		return wish.value >= NEW \
				and income.get_minutes_until(wish.cost, _settlement.storage) < Income.NEVER)


func _try(wish: Wish) -> bool:
	if not _settlement.storage.can_pay(wish.cost):
		return false
	if not wish.buy.call():
		_given_up[wish.id] = _played + 600.0
		return false
	bought.emit(wish)
	return true


func _is_small_change(goal: Wish, wish: Wish) -> bool:
	return wish.cost.keys().all(func(resource: ResourceDef) -> bool:
		var stock := _settlement.storage.get_amount(resource.id)
		var spare: float = stock - goal.cost.get(resource, 0.0)
		return wish.cost[resource] <= maxf(stock * SMALL_CHANGE, spare))


func _plan_workers() -> void:
	var recipes: Array[RecipeDef] = []
	for building in _settlement.buildings.get_all():
		if building.definition.production != null:
			for recipe in _settlement.production.get_recipes(building):
				if not recipes.has(recipe):
					recipes.append(recipe)
	var wishes := get_wishes()
	_work_on_projects(wishes)
	var goals := wishes.slice(0, 5)
	var unlocks := _get_next_unlocks(wishes)
	for unlock: Wish in unlocks.slice(0, 2):
		if not goals.has(unlock):
			goals.push_front(unlock)
	# The others take longest, so somebody should be working on them already.
	for unlock: Wish in unlocks.slice(2, 8):
		if not goals.has(unlock):
			goals.append(unlock)
	# Something never made before is worth a try, if only to see what it is for.
	for recipe in recipes:
		if not _settlement.storage.is_known(recipe.output) \
				and _settlement.storage.is_known(recipe.input):
			goals.push_front(Wish.new("try " + recipe.id, Amounts.times(recipe.output, 100.0),
					NEW, Callable()))
	for gear in _get_best_gear(recipes):
		if _settlement.storage.get_amount(gear.id) < EXPLORERS:
			goals.push_front(Wish.new("gear", {gear: float(EXPLORERS)}, NEW, Callable()))
	var project := _world.projects.current
	if project != null:
		var missing: Dictionary[ResourceDef, float] = {}
		for resource in project.get_cost():
			missing[resource] = project.get_missing(resource)
		goals.append(Wish.new("project", missing, NEW, Callable()))
	_planner.assign(goals, recipes)


# The strongest weapon and the strongest armour it knows how to make from what it has seen.
func _get_best_gear(recipes: Array[RecipeDef]) -> Array[ResourceDef]:
	var weapon: ResourceDef
	var armour: ResourceDef
	for recipe in recipes:
		if not _settlement.storage.is_known(recipe.input):
			continue
		for resource in recipe.output:
			if resource.is_weapon() and (weapon == null
					or resource.arms_strength > weapon.arms_strength):
				weapon = resource
			if resource.is_armour() and (armour == null
					or resource.armour_strength > armour.armour_strength):
				armour = resource
	return [weapon, armour].filter(
			func(resource: ResourceDef) -> bool: return resource != null)


# --- Wishes ---

func _wish_for_people(wishes: Array[Wish]) -> void:
	var workforce := _settlement.workforce
	if workforce.is_hiring() and workforce.has_room():
		wishes.append(Wish.new("worker", workforce.get_cost(), 4.0, workforce.hire))
	var farms := _settlement.land.get_gatherers_of(_field)
	if _settlement.construction.is_tile_known(_field) \
			and _settlement.land.count_planted() < 12 * farms.size():
		wishes.append(Wish.new("field", _settlement.construction.prices.get_tile_cost(_field),
				4.0 if _is_held_up_by_food() else 1.5, func() -> bool:
					var hex := _sites.pick_field()
					return hex != RegionMap.NOWHERE \
							and _settlement.construction.plant(_field, hex)))


func _wish_for_buildings(wishes: Array[Wish]) -> void:
	for building: BuildingDef in _catalog.buildings.values():
		if building.tier > 1 or not _settlement.construction.is_known(building):
			continue
		var value := _get_building_value(building)
		if value > 0.0:
			wishes.append(Wish.new(building.id,
					_settlement.construction.prices.get_building_cost(building), value,
					_build.bind(building)))


# The first of a kind is always welcome, later ones only for a reason.
func _get_building_value(building: BuildingDef) -> float:
	var count := _settlement.buildings.count(building)
	if building.is_mine():
		return _get_mine_value(_sites.pick(building))
	if count == 0:
		return NEW
	if building.housing != null:
		return 4.0 if not _settlement.workforce.has_room() and not _is_short_of_food() else 0.0
	if building.reveal_radius >= 4:
		return 4.0 if _needs_to_explore() else 0.0
	if building.gathering != null:
		if building.gathering.resource_tiles.has(_field):
			# Another farm only once the ones there are have no land left.
			return 4.0 if _is_held_up_by_food() and (_sites.pick_field() == RegionMap.NOWHERE
					or _settlement.land.count_planted() >= 6 * count) else 0.0
		if not _are_full(building):
			return 0.0
		return 4.0 if _is_running_out_of_what_it_gathers(building) else 2.0
	return 0.0


# A mineral it has none of is worth a lot, more of the same only a little.
func _get_mine_value(site: Vector2i) -> float:
	if site == RegionMap.NOWHERE:
		return 0.0
	return 1.0 if _sites.is_mined(_settlement.map.get_known_deposit(site)) else NEW


func _wish_for_knowledge(wishes: Array[Wish]) -> void:
	var storage := _settlement.storage
	for discovery in _world.discoveries.get_all():
		if _world.discoveries.is_revealed(discovery) and _world.discoveries.is_available(discovery):
			wishes.append(Wish.new(discovery.id, _world.discoveries.get_cost(discovery), NEW,
					_world.discoveries.make.bind(discovery, storage)))
	for hex: Vector2i in _settlement.map.deposits:
		if _settlement.exploration.knows_caves() and _settlement.map.is_unexplored_cave(hex) \
				and storage.is_known(
				_settlement.exploration.get_cave_cost()):
			wishes.append(Wish.new("cave", _settlement.exploration.get_cave_cost(), 4.0,
					_settlement.exploration.explore_cave.bind(hex, storage)))
			break
	var one := BuyAmount.levels(1)
	for research in _world.research.get_all():
		if _world.research.is_known(research, storage) \
				and not _world.research.is_finished(research):
			var level := _world.research.get_level(research)
			wishes.append(Wish.new("research " + research.id,
					_world.research.get_cost(level, research), 2.0 / (1.0 + 0.2 * level),
					func() -> bool: return _world.research.buy(research, one, storage) > 0))


func _wish_for_better_buildings(wishes: Array[Wish]) -> void:
	for building in _settlement.buildings.get_all():
		var hex := building.position
		var next := _settlement.construction.get_next_tier(hex)
		if next != null and not (next.housing != null and _is_short_of_food()):
			wishes.append(Wish.new(next.id,
					_settlement.construction.prices.get_building_cost(next, hex),
					NEW if _settlement.buildings.count(next) == 0 else 3.0,
					_settlement.construction.rebuild.bind(hex)))
		if building.definition.grows_in_place:
			var value := _get_growth_value()
			if value > 0.0:
				wishes.append(Wish.new(building.definition.id,
						_settlement.upgrades.get_cost(building.level, building), value,
						_buy_level.bind(building)))
		elif _settlement.upgrades.can_have_levels(building):
			wishes.append(Wish.new("upgrade " + building.definition.id,
					_settlement.upgrades.get_cost(building.level, building),
					_get_level_value(building.level),
					_buy_level.bind(building)))


func _buy_level(building: BuildingInstance) -> bool:
	return _settlement.upgrades.buy(building, BuyAmount.levels(1)) > 0


# More room for everything only helps once something needs it.
func _get_growth_value() -> float:
	return NEW if _is_kept_from_something_new else (4.0 if _is_storage_too_small() else 0.0)


# One of each kind, where it brings the most, and better versions of those it has.
func _wish_for_outposts(wishes: Array[Wish]) -> void:
	var outposts := _world.outposts
	for outpost in outposts.get_built():
		wishes.append(Wish.new("improve outpost", outposts.get_improve_cost(outpost), 2.0,
				outposts.improve.bind(outpost, _settlement.storage)))
	if not outposts.is_known():
		return
	var best: Dictionary[OutpostDef, WorldRegion] = {}
	for region: WorldRegion in _world.map.regions.values():
		var kind := outposts.get_kind(region)
		if outposts.all.any(func(outpost: Outpost) -> bool: return outpost.definition == kind) \
				or outposts.get_obstacle(region, _world) != Outposts.Obstacle.NONE:
			continue
		if not best.has(kind) or outposts.get_expected_per_minute(region, _settlement.region) \
				> outposts.get_expected_per_minute(best[kind], _settlement.region):
			best[kind] = region
	for kind in best:
		wishes.append(Wish.new(kind.id, outposts.get_cost(kind), NEW, func() -> bool:
			_call_back(kind.workers)
			return outposts.build(best[kind], _world)))


# The closer the next milestone, the more one wants to get there.
func _get_level_value(level: int) -> float:
	return 0.5 if _catalog.rules.buildings.get_next_milestone(level) - level > 3 else 1.0


func _build(building: BuildingDef) -> bool:
	var hex := _sites.pick(building)
	return hex != RegionMap.NOWHERE and _settlement.construction.build(building, hex)


# --- Judging the situation ---

func _is_short_of_food() -> bool:
	var made := 0.0
	for farm in _settlement.land.get_gatherers_of(_field):
		var before := farm.worker_count
		farm.worker_count = _settlement.gathering.get_useful_worker_count(farm)
		made += Income.get_output(_settlement, farm).get(_food, 0.0)
		farm.worker_count = before
	return made < 60.0 + 2.0 * _settlement.upkeep.get_all_needs().get(_food, 0.0)


# Nearly everything costs food, so a store that never fills slows down all the rest.
func _is_held_up_by_food() -> bool:
	return _is_short_of_food() or _settlement.storage.get_amount(_food.id) \
			< HELD_UP_BELOW * _settlement.storage.get_capacity(_food)


func _is_running_out_of_what_it_gathers(building: BuildingDef) -> bool:
	var income := Income.new(_settlement)
	return building.gathering.resource_tiles.any(func(tile: TileDef) -> bool:
		return tile.yields.keys().any(func(resource: ResourceDef) -> bool:
			return income.is_running_out(resource, _settlement.storage)))


func _is_storage_too_small() -> bool:
	var full := _catalog.resources.values().filter(func(resource: ResourceDef) -> bool:
		return _settlement.storage.get_amount(resource.id) \
				>= 0.9 * _settlement.storage.get_capacity(resource))
	return full.size() >= 2 or full.has(_food)


# Every map has some minerals, so a player keeps looking for those that are missing,
# and for land that something new could work.
func _needs_to_explore() -> bool:
	if _catalog.buildings.values().any(_is_waiting_for_land):
		return true
	return not _settlement.map.deposits.keys().any(_settlement.map.is_unexplored_cave) \
			and _catalog.get_deposits().any(func(resource: ResourceDef) -> bool:
				return resource.is_mandatory and not _settlement.storage.known.has(resource.id))


func _is_waiting_for_land(building: BuildingDef) -> bool:
	return building.tier <= 1 and building.gathering != null and not building.is_mine() \
			and _settlement.construction.is_known(building) \
			and _settlement.buildings.count(building) == 0 \
			and _sites.pick(building) == RegionMap.NOWHERE


func _are_full(definition: BuildingDef) -> bool:
	return _settlement.buildings.get_of_kind(definition).all(
			func(building: BuildingInstance) -> bool:
				return building.worker_count \
						>= _settlement.gathering.get_useful_worker_count(building))
