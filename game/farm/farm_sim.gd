class_name FarmSim
extends RefCounted
## Rules and state of one settlement: its fields, farmsteads, lumber camps,
## mines, huts, craft buildings, research, workers, and the forests, ruins and
## caves around them. Has no nodes, input or drawing, so it can run headless in
## tests and be displayed by any view.

## Resources, land, buildings, workers or unlocks changed.
signal changed
signal harvested(hex: Vector2i, by_worker: bool)
signal chopped(hex: Vector2i)
signal ruins_explored(hex: Vector2i)
signal cave_explored(hex: Vector2i)
## A landmark came into sight for the first time.
signal landmark_found(hex: Vector2i)
## A traveller came to the camp, or left.
signal traveller_changed
## A craft building or mine made one of its product.
signal produced(hex: Vector2i)
## The player clicked land or a craft building and sped it up a little.
signal worked(hex: Vector2i)
## A carrier brought goods from the building on [param hex] to the camp or
## to the building it supplies.
signal delivered(hex: Vector2i)

enum DemolishProblem {
	NONE,
	NOTHING_THERE,
	LAST_FIELD, ## Without any field there could never be a farmstead again.
	WORKERS_NEED_ROOM,
}

## Adding up fractions can end just short of 1.0, which would cost an extra
## click, so anything this close counts as finished.
const DONE := 0.9999
## Keeps absurdly high prices within what an int can hold.
const MAX_COST := 1e15
## Homes take what they need in beats of this length.
const HOME_SECONDS := 1.0
## How often roads nobody uses are checked for fading.
const FADING_SECONDS := 5.0
## One press never buys more levels than this, so it always ends quickly.
const MAX_LEVELS_AT_ONCE := 10000
const _NOTHING_TO_BUY := {"levels": 0, "cost": {}}
## The camp's spot on the discovery grid, where every path starts.
const DISCOVERY_ORIGIN := Vector2i.ZERO
## Where a gathering building sends to when no building uses its goods.
const NO_TARGET := Vector2i(-99999, -99999)

var balance: FarmBalance

var food := 0
var wood := 0
var settlement_hex: Vector2i
## Growth of each farmland, from 0.0 (bare) to 1.0 (ripe).
var farmland: Dictionary[Vector2i, float] = {}
## Growth of each forest, from 0.0 (just chopped) to 1.0 (fully grown).
var forests: Dictionary[Vector2i, float] = {}
## Set of hexes with unexplored ruins.
var ruins: Dictionary[Vector2i, bool] = {}
var farmsteads: Dictionary[Vector2i, GatheringPlace] = {}
var lumber_camps: Dictionary[Vector2i, GatheringPlace] = {}
var hunting_cabins: Dictionary[Vector2i, GatheringPlace] = {}
## Animals in forests that were hunted. A forest not listed is full.
var game: Dictionary[Vector2i, float] = {}
var mines: Dictionary[Vector2i, Mine] = {}
## What the player knows each explored cave holds.
var explored_caves: Dictionary[Vector2i, MineralDefinition] = {}
## How good each home is: 0 is a plain hut, 1 the first of balance.homes.
var huts: Dictionary[Vector2i, int] = {}
## Climate bands with something built in them, the camp's included.
var settled_climates: Dictionary[TerrainMap.Climate, bool] = {}
## Set of hexes with a storehouse, which raises every storage cap.
var storehouses: Dictionary[Vector2i, bool] = {}
## In order of turns at scarce ingredients: the one waiting longest comes first.
var craft_buildings: Dictionary[Vector2i, CraftBuilding] = {}
var are_lumber_camps_unlocked := false
var ruins_explored_count := 0
## Set of hexes the player can see. Nothing can be done outside it.
var revealed: Dictionary[Vector2i, bool] = {}
## All workers, whether they are assigned somewhere or not.
var worker_count := 0
var home_supply := HomeSupply.new()
var transport: Transport

var idle_worker_count: int:
	get:
		var count := worker_count
		for workplaces: Dictionary in [farmsteads, lumber_camps, hunting_cabins, mines,
				craft_buildings]:
			for workplace: Workplace in workplaces.values():
				count -= workplace.worker_count
		return count

var _terrain: TerrainMap
var _caves: Dictionary[Vector2i, MineralDefinition] = {}
## Rare natural features. Their hexes can't be built on.
var landmarks: Dictionary[Vector2i, LandmarkDefinition] = {}
## Who is visiting now, and what travellers remember. The visit itself isn't
## saved: a traveller leaves when the game closes.
var visits: TravellerVisits
## A pilgrim's blessing: every worker works this share faster while it lasts.
## Not saved, and ends when the game closes.
var blessing := 0.0
var blessing_seconds_left := 0.0
# How many steps each soil-improving landmark has made the land better.
var _soil_steps: Dictionary[Vector2i, int] = {}
var _minerals: Dictionary[MineralDefinition, int] = {}
var _products: Dictionary[CraftBuildingDefinition, int] = {}
var _research_levels: Dictionary[ResearchDefinition, int] = {}
var _discoveries: Dictionary[DiscoveryDefinition, bool] = {}
var _seconds_since_home_beat := 0.0
# Ways to the camp have to be found again: something was built, taken down, or
# roads changed.
var _are_ways_old := true
var _seconds_since_fading := 0.0
# What each building and field cost, improvements included, by ingredient.
var _spent: Dictionary[Vector2i, Dictionary] = {}


func _init(terrain: TerrainMap, layout: StartingLayout, farm_balance: FarmBalance) -> void:
	_terrain = terrain
	balance = farm_balance
	settlement_hex = layout.settlement_hex
	farmland[layout.field_hex] = 0.0
	ruins = layout.ruins.duplicate()
	_caves = layout.caves
	landmarks = layout.landmarks
	settled_climates[terrain.get_climate(settlement_hex)] = true
	transport = Transport.new(farm_balance)
	visits = TravellerVisits.new(farm_balance)
	transport.add_lasting_roads(layout.old_roads)
	transport.add_lasting_roads(layout.ice)
	transport.roads_changed.connect(func() -> void: _are_ways_old = true)
	for hex in terrain.forests:
		forests[hex] = 1.0
	_reveal_from_everything()


## Advances growth and workers. Call with a fixed timestep.
func tick(delta: float) -> void:
	transport.clock += delta
	_improve_soil()
	if blessing_seconds_left > 0.0:
		blessing_seconds_left = maxf(blessing_seconds_left - delta, 0.0)
		if blessing_seconds_left == 0.0:
			blessing = 0.0
			changed.emit()
	if visits.tick(self, delta):
		traveller_changed.emit()
		changed.emit()
	_seconds_since_fading += delta
	if _seconds_since_fading >= FADING_SECONDS:
		_seconds_since_fading = 0.0
		transport.fade_unused_roads()
	if _are_ways_old:
		find_ways()
	for hex in farmland:
		if has_farmstead_in_reach(hex):
			farmland[hex] = minf(farmland[hex] + delta / get_field_grow_seconds(hex), 1.0)
	for hex in forests:
		forests[hex] = minf(forests[hex] + delta / get_forest_regrow_seconds(hex), 1.0)
	_seconds_since_home_beat += delta
	if _seconds_since_home_beat >= HOME_SECONDS * DONE:
		supply_homes(_seconds_since_home_beat)
		_seconds_since_home_beat = 0.0

	var work := delta * get_work_speed()
	for hex in farmsteads:
		_tick_workers(farmsteads[hex], work * get_upgrade_factor(hex), get_harvest_seconds(),
				get_fields_in_farmstead_reach.bind(hex), _harvest_into.bind(hex),
				get_fields_per_trip(hex))
	for hex in lumber_camps:
		_tick_workers(lumber_camps[hex], work * get_upgrade_factor(hex), get_chop_seconds(),
				get_forests_in_camp_reach.bind(hex), _chop_into.bind(hex))
	for hex in hunting_cabins:
		_tick_workers(hunting_cabins[hex], work * get_upgrade_factor(hex), balance.hunt_seconds,
				get_hunting_grounds.bind(hex), _hunt_into.bind(hex))
	_regrow_game(delta)
	for hex in mines:
		_advance_mine(hex, work)
	for hex in get_carrier_hexes():
		_tick_carrier(hex, delta)
	_tick_craft_buildings(work)


# --- Saving ---

func to_save_data() -> Dictionary:
	return {
		"food": food,
		"wood": wood,
		"worker_count": worker_count,
		"are_lumber_camps_unlocked": are_lumber_camps_unlocked,
		"farmland": Dictionary(farmland),
		"forests": Dictionary(forests),
		"ruins": ruins.keys(),
		"ruins_explored_count": ruins_explored_count,
		"revealed": revealed.keys(),
		"farmsteads": _gathering_places_to_data(farmsteads),
		"lumber_camps": _gathering_places_to_data(lumber_camps),
		"hunting_cabins": _gathering_places_to_data(hunting_cabins),
		"game": Dictionary(game),
		"huts": Dictionary(huts),
		"storehouses": storehouses.keys(),
		"discoveries": _discoveries.keys().map(func(discovery: DiscoveryDefinition) -> String:
			return String(discovery.id)),
		"settled_climates": settled_climates.keys(),
		"spent": _map_values(_spent, func(price: Dictionary) -> Dictionary:
			return _map_keys(price, _get_ingredient_id)),
		"home_supply": home_supply.to_save_data(_get_ingredient_id),
		"transport": transport.to_save_data(),
		"soil_steps": _soil_steps,
		"travellers": visits.to_save_data(),
		"deliveries": _deliveries_to_data(),
		"seconds_since_home_beat": _seconds_since_home_beat,
		"explored_caves": explored_caves.keys(),
		"mines": _map_values(mines, func(mine: Mine) -> Dictionary:
			return {"workers": mine.worker_count, "progress": mine.progress, "level": mine.level,
					"upgrade_level": mine.upgrade_level,
					"second_mineral": "" if mine.second_mineral == null
							else String(mine.second_mineral.id),
					"second_progress": mine.second_progress}),
		"craft_buildings": _map_values(craft_buildings,
			func(building: CraftBuilding) -> Dictionary:
				return {"id": String(building.definition.id), "workers": building.worker_count,
						"progress": building.progress, "level": building.level,
						"upgrade_level": building.upgrade_level,
						"is_remote": building.is_remote}),
		"minerals": _counts_to_data(_minerals),
		"products": _counts_to_data(_products),
		"research": _counts_to_data(_research_levels),
	}


## Rebuilds a saved settlement on its own map. Buildings, minerals and research
## that no longer exist in the game are left out; their workers become idle.
static func from_save_data(data: Dictionary, terrain: TerrainMap, layout: StartingLayout,
		farm_balance: FarmBalance) -> FarmSim:
	var sim := FarmSim.new(terrain, layout, farm_balance)
	sim.food = data.food
	sim.wood = data.wood
	sim.worker_count = data.worker_count
	sim.are_lumber_camps_unlocked = data.are_lumber_camps_unlocked
	sim.farmland.assign(data.farmland)
	sim.forests.assign(data.forests)
	sim.ruins.clear()
	for hex: Vector2i in data.ruins:
		sim.ruins[hex] = true
	if data.has("discoveries"):
		for id: String in data.discoveries:
			var discovery := farm_balance.find_discovery(StringName(id))
			if discovery != null:
				sim._discoveries[discovery] = true
	for climate: int in data.get("settled_climates", []):
		sim.settled_climates[climate as TerrainMap.Climate] = true
	# Saves from before storage caps have none.
	for hex: Vector2i in data.get("storehouses", []):
		sim.storehouses[hex] = true
	for hex: Vector2i in data.huts:
		# Saves from before better homes only list where the huts are.
		var level: int = data.huts[hex] if data.huts is Dictionary else 0
		sim.huts[hex] = mini(level, farm_balance.homes.size())
	# Saves from before anything could be taken down have no prices.
	var spent: Dictionary = data.get("spent", {})
	for hex: Vector2i in spent:
		sim._spent[hex] = _map_keys(spent[hex], sim._find_ingredient)
		sim._spent[hex].erase(null)
	# Saves from before homes needed anything have neither of these.
	sim.home_supply.load_save_data(data.get("home_supply", {}), sim._find_ingredient)
	sim._seconds_since_home_beat = data.get("seconds_since_home_beat", 0.0)
	_load_gathering_places(sim.farmsteads, data.farmsteads, farm_balance.farmstead_tiers.size())
	_load_gathering_places(
			sim.lumber_camps, data.lumber_camps, farm_balance.lumber_camp_tiers.size())
	_load_gathering_places(sim.hunting_cabins, data.get("hunting_cabins", {}), 0)
	sim.game.assign(data.get("game", {}))
	for hex: Vector2i in data.explored_caves:
		if sim._caves.has(hex):
			sim.explored_caves[hex] = sim._caves[hex]
	for hex: Vector2i in data.mines:
		if sim.explored_caves.has(hex):
			var mine := Mine.new(sim.explored_caves[hex])
			mine.worker_count = data.mines[hex].workers
			mine.progress = data.mines[hex].progress
			mine.level = mini(data.mines[hex].get("level", 0), farm_balance.mine_tiers.size())
			mine.second_mineral = farm_balance.find_mineral(data.mines[hex].get("second_mineral", ""))
			mine.second_progress = data.mines[hex].get("second_progress", 0.0)
			mine.upgrade_level = data.mines[hex].get("upgrade_level", 0)
			sim.mines[hex] = mine
	for hex: Vector2i in data.craft_buildings:
		var saved: Dictionary = data.craft_buildings[hex]
		var definition := farm_balance.find_craft_building(saved.id)
		if definition != null:
			var building := CraftBuilding.new(definition)
			building.worker_count = saved.workers
			building.progress = saved.progress
			building.upgrade_level = saved.get("upgrade_level", 0)
			building.is_remote = saved.get("is_remote", false)
			building.level = mini(saved.get("level", 0),
					farm_balance.get_craft_building_tiers(definition).size())
			sim.craft_buildings[hex] = building
	_load_counts(sim._minerals, data.minerals, farm_balance.find_mineral)
	_load_counts(sim._products, data.products, farm_balance.find_craft_building)
	# Saves from before research had its name call it upgrades.
	_load_counts(sim._research_levels, data.get("research", data.get("upgrades", {})),
			farm_balance.find_research)
	# Saves from before there was anything hidden have neither of these.
	sim.ruins_explored_count = data.get(
			"ruins_explored_count", layout.ruins.size() - sim.ruins.size())
	for hex: Vector2i in data.get("revealed", []):
		sim.revealed[hex] = true
	sim._reveal_from_everything()
	# Saves from before carriers have neither: everything was in stock then.
	# Needs the buildings, so it comes last.
	sim.transport.load_save_data(data.get("transport", {}))
	sim.visits.load_save_data(data.get("travellers", {}))
	var soil_steps: Dictionary = data.get("soil_steps", {})
	for hex: Vector2i in soil_steps:
		sim._soil_steps[hex] = soil_steps[hex]
	sim._load_deliveries(data.get("deliveries", {}))
	if not data.has("discoveries"):
		sim._grant_discoveries_in_use()
	return sim


## How much there is of &"food", &"wood", a [MineralDefinition] or the product
## of a [CraftBuildingDefinition].
func get_stock(ingredient: Variant) -> int:
	if ingredient is MineralDefinition:
		return get_mineral_count(ingredient)
	if ingredient is CraftBuildingDefinition:
		return get_product_count(ingredient)
	return food if ingredient == &"food" else wood


func set_stock(ingredient: Variant, amount: int) -> void:
	if ingredient is MineralDefinition:
		_minerals[ingredient] = amount
	elif ingredient is CraftBuildingDefinition:
		_products[ingredient] = amount
	elif ingredient == &"food":
		food = amount
	else:
		wood = amount


# --- Discoveries ---

## Whether a discovery has been made. Null, for things that need none, counts
## as made.
func is_discovered(discovery: DiscoveryDefinition) -> bool:
	return discovery == null or _discoveries.has(discovery)


## Not made yet, but everything it needs first is.
func accept_traveller() -> bool:
	if not visits.accept(self):
		return false
	traveller_changed.emit()
	changed.emit()
	return true


func send_traveller_away() -> void:
	visits.send_away(self)
	traveller_changed.emit()
	changed.emit()


## Whether a discovery shows on the grid: made, or next to the camp's spot or
## to something made. Shown ones that can't be made yet are a preview.
func is_discovery_revealed(discovery: DiscoveryDefinition) -> bool:
	if is_discovered(discovery):
		return true
	return HexMath.neighbors(discovery.grid_hex).any(func(hex: Vector2i) -> bool:
		return hex == DISCOVERY_ORIGIN or balance.discoveries.any(
				func(made: DiscoveryDefinition) -> bool:
					return made.grid_hex == hex and is_discovered(made)))


func is_discovery_available(discovery: DiscoveryDefinition) -> bool:
	return not is_discovered(discovery) and discovery.prerequisites.all(is_discovered) \
			and has_place(discovery.needs_place, discovery.landmark)


## Whether what a discovery needs on the map stands somewhere. [param landmark]
## is the one a mine has to stand on, for MINE_ON_LANDMARK.
func has_place(place: DiscoveryDefinition.Place, landmark: LandmarkDefinition = null) -> bool:
	match place:
		DiscoveryDefinition.Place.HOME_IN_COLD:
			return huts.keys().any(func(hex: Vector2i) -> bool:
				return get_climate(hex) in [TerrainMap.Climate.FREEZING, TerrainMap.Climate.COLD])
		DiscoveryDefinition.Place.FIELD_IN_HOT:
			return farmland.keys().any(func(hex: Vector2i) -> bool:
				return get_climate(hex) in [TerrainMap.Climate.HOT, TerrainMap.Climate.SCORCHING])
		DiscoveryDefinition.Place.FIELD_BY_MOUNTAIN:
			return farmland.keys().any(is_by_mountain)
		DiscoveryDefinition.Place.MINE_ON_LANDMARK:
			return mines.keys().any(func(hex: Vector2i) -> bool:
				return landmarks.get(hex) == landmark)
	return true


# Clover meadows make the land around them better over time. Driven by the
# transport clock, which time away moves on too, so it catches up afterwards.
func _improve_soil() -> void:
	for hex in landmarks:
		var landmark := landmarks[hex]
		if landmark.effect != LandmarkDefinition.Effect.IMPROVE_SOIL or landmark.amount <= 0.0:
			continue
		var due := floori(transport.clock / (landmark.amount * 60.0))
		while _soil_steps.get(hex, 0) < due:
			var poorest := _get_next_soil_to_improve(hex, landmark.reach)
			if poorest == NO_TARGET:
				break
			_terrain.soil[poorest] += 1
			_soil_steps[hex] = _soil_steps.get(hex, 0) + 1
			changed.emit()


func _get_next_soil_to_improve(center: Vector2i, reach: int) -> Vector2i:
	var best := NO_TARGET
	for hex in HexMath.hexes_in_range(center, reach):
		if hex == center or not _terrain.soil.has(hex) \
				or _terrain.soil[hex] in [TerrainMap.Soil.RICH, TerrainMap.Soil.FROZEN]:
			continue
		if best == NO_TARGET or HexMath.distance(hex, center) < HexMath.distance(best, center):
			best = hex
	return best


func _on_landmark_found(hex: Vector2i) -> void:
	var landmark := landmarks[hex]
	landmark_found.emit(hex)
	if landmark.effect == LandmarkDefinition.Effect.LOOKOUT:
		_add_knowledge(roundi(landmark.amount))
		reveal_around(hex, landmark.reach)


## Whether a landmark with this effect reaches [param hex].
func is_near_landmark(hex: Vector2i, effect: LandmarkDefinition.Effect) -> bool:
	return get_landmark_strength(hex, effect) > 0.0


## The strongest amount of the landmarks with this effect that reach
## [param hex], or 0.0 if none does.
func get_landmark_strength(hex: Vector2i, effect: LandmarkDefinition.Effect) -> float:
	var strength := 0.0
	for landmark_hex in landmarks:
		var landmark := landmarks[landmark_hex]
		if landmark.effect == effect and HexMath.distance(landmark_hex, hex) <= landmark.reach:
			strength = maxf(strength, landmark.amount)
	return strength


func is_by_mountain(hex: Vector2i) -> bool:
	return HexMath.neighbors(hex).any(func(neighbor: Vector2i) -> bool:
		return _terrain.mountains.has(neighbor))


## The sum of what made discoveries with this effect give.
func get_discovery_effect(effect: DiscoveryDefinition.Effect) -> float:
	var total := 0.0
	for discovery in _discoveries:
		if discovery.effect == effect:
			total += discovery.effect_amount
	return total


func get_knowledge() -> int:
	return 0 if balance.knowledge_source == null else get_product_count(balance.knowledge_source)


## Knowledge and materials, by ingredient.
func get_discovery_cost(discovery: DiscoveryDefinition) -> Dictionary:
	var cost := {}
	if balance.knowledge_source != null and discovery.knowledge_cost > 0:
		cost[balance.knowledge_source] = discovery.knowledge_cost
	for product in discovery.product_costs:
		cost[product] = cost.get(product, 0) + discovery.product_costs[product]
	for mineral in discovery.mineral_costs:
		cost[mineral] = cost.get(mineral, 0) + discovery.mineral_costs[mineral]
	return cost


func can_discover(discovery: DiscoveryDefinition) -> bool:
	if not balance.discoveries.has(discovery) or not is_discovery_available(discovery):
		return false
	var cost := get_discovery_cost(discovery)
	return cost.keys().all(func(ingredient: Variant) -> bool:
		return get_stock(ingredient) >= cost[ingredient])


func discover(discovery: DiscoveryDefinition) -> bool:
	if not can_discover(discovery):
		return false
	var cost := get_discovery_cost(discovery)
	for ingredient: Variant in cost:
		set_stock(ingredient, get_stock(ingredient) - cost[ingredient])
	_discoveries[discovery] = true
	changed.emit()
	return true


func _add_knowledge(amount: int) -> void:
	if balance.knowledge_source != null:
		add_to_stock(balance.knowledge_source, amount)


# The first building in a new climate band teaches something.
func _settle_climate(hex: Vector2i) -> void:
	var climate := get_climate(hex)
	if not settled_climates.has(climate):
		settled_climates[climate] = true
		_add_knowledge(balance.new_climate_knowledge)


# Saves from before discoveries have buildings that would need some. Granting
# those, with what they need first, keeps the player from losing anything.
func _grant_discoveries_in_use() -> void:
	var needed: Array[DiscoveryDefinition] = []
	for hex in huts.keys() + get_outposts() + craft_buildings.keys():
		var tiers := _get_tiers(hex)
		for level in get_building_level(hex):
			needed.append(tiers[level].discovery)
	for building: CraftBuilding in craft_buildings.values():
		needed.append(building.definition.discovery)
	while not needed.is_empty():
		var discovery: DiscoveryDefinition = needed.pop_back()
		if discovery != null and not _discoveries.has(discovery):
			_discoveries[discovery] = true
			needed.append_array(discovery.prerequisites)


# --- Storage ---

## The most the camp holds of &"food", &"wood", a [MineralDefinition] or the
## product of a [CraftBuildingDefinition].
func get_storage(ingredient: Variant) -> int:
	var base: float
	if ingredient is MineralDefinition:
		base = balance.mineral_storage * ingredient.storage_scale
	elif ingredient is CraftBuildingDefinition:
		base = balance.product_storage * ingredient.storage_scale
	elif ingredient == &"food":
		base = balance.food_storage
	else:
		base = balance.wood_storage
	var storehouse_count := float(storehouses.size())
	if ingredient is StringName and ingredient == &"food":
		# Natural cold storage makes nearby storehouses count for more.
		for hex in storehouses:
			storehouse_count += get_landmark_strength(hex, LandmarkDefinition.Effect.FOOD_STORE)
	return roundi(minf(base * pow(balance.storehouse_storage_growth, storehouse_count),
			MAX_COST))


func get_room(ingredient: Variant) -> int:
	return maxi(get_storage(ingredient) - get_stock(ingredient), 0)


## Adds what fits and returns how much that was. A stock already above its cap,
## from before caps or after taking a storehouse down, keeps what it has.
func add_to_stock(ingredient: Variant, amount: int) -> int:
	var added := mini(amount, get_room(ingredient))
	if added > 0:
		set_stock(ingredient, get_stock(ingredient) + added)
	return maxi(added, 0)


func get_storehouse_cost() -> int:
	return _scaled_cost(balance.storehouse_base_cost, balance.storehouse_cost_growth,
			storehouses.size())


func get_storehouse_wood_cost() -> int:
	return _get_wood_price(_scaled_cost(balance.storehouse_base_wood_cost,
			balance.storehouse_cost_growth, storehouses.size()))


## Storehouses come with the first hut, like craft buildings.
func can_afford_storehouse() -> bool:
	return not huts.is_empty() and food >= get_storehouse_cost() \
			and wood >= get_storehouse_wood_cost()


func buy_storehouse_at(hex: Vector2i) -> bool:
	if not can_afford_storehouse() or not can_place_in_village(hex):
		return false
	_pay_for(hex, get_storehouse_cost(), get_storehouse_wood_cost(), {})
	storehouses[hex] = true
	reveal_around(hex, balance.village_sight)
	_are_ways_old = true
	_clear_forest(hex)
	changed.emit()
	return true


## The camp and the village around it, which carriers cross as if paved.
func is_town(hex: Vector2i) -> bool:
	return hex == settlement_hex or huts.has(hex) or storehouses.has(hex) \
			or (craft_buildings.has(hex) and not craft_buildings[hex].is_remote)


func _get_ingredient_id(ingredient: Variant) -> String:
	return String(ingredient.id if ingredient is Resource else ingredient)


func _find_ingredient(id: StringName) -> Variant:
	if id == &"food" or id == &"wood":
		return id
	var mineral := balance.find_mineral(id)
	return mineral if mineral != null else balance.find_craft_building(id)


static func _gathering_places_to_data(places: Dictionary[Vector2i, GatheringPlace]) -> Dictionary:
	return _map_values(places, func(place: GatheringPlace) -> Dictionary:
		return {"cooldowns": Array(place.cooldowns), "next_target": place.next_target,
				"level": place.level, "upgrade_level": place.upgrade_level})


static func _load_gathering_places(places: Dictionary[Vector2i, GatheringPlace],
		data: Dictionary, max_level: int) -> void:
	for hex: Vector2i in data:
		var place := GatheringPlace.new()
		place.cooldowns.assign(data[hex].cooldowns)
		place.worker_count = place.cooldowns.size()
		place.next_target = data[hex].next_target
		# Saves from before better workplaces have no level.
		place.level = mini(data[hex].get("level", 0), max_level)
		place.upgrade_level = data[hex].get("upgrade_level", 0)
		places[hex] = place


static func _map_values(source: Dictionary, convert: Callable) -> Dictionary:
	var result := {}
	for key: Variant in source:
		result[key] = convert.call(source[key])
	return result


static func _map_keys(source: Dictionary, convert: Callable) -> Dictionary:
	var result := {}
	for key: Variant in source:
		result[convert.call(key)] = source[key]
	return result


# Definitions are saved by their id, because a save must not contain objects.
static func _counts_to_data(counts: Dictionary) -> Dictionary:
	var result := {}
	for definition: Resource in counts:
		result[String(definition.id)] = counts[definition]
	return result


static func _load_counts(counts: Dictionary, data: Dictionary, find: Callable) -> void:
	for id: String in data:
		var definition: Resource = find.call(StringName(id))
		if definition != null:
			counts[definition] = data[id]


# --- Gathering by hand ---

## One click on farmland or a reachable forest: it grows by a fixed share, and
## is harvested or chopped right away if that makes it fully grown.
## One click on a craft building does part of the work on its next product.
func work(hex: Vector2i) -> bool:
	if farmland.has(hex):
		farmland[hex] = _grow_by_click(farmland[hex], balance.farmland_clicks)
		worked.emit(hex)
		harvest(hex)
		return true
	if can_reach_forest(hex):
		forests[hex] = _grow_by_click(forests[hex], balance.forest_clicks)
		worked.emit(hex)
		chop(hex)
		return true
	if craft_buildings.has(hex) and can_craft(hex):
		var strength := 1.0 + _get_bonus(ResearchDefinition.Effect.CRAFT_CLICKS)
		worked.emit(hex)
		_advance_craft(hex, strength / craft_buildings[hex].definition.clicks_per_product)
		return true
	return false


## Harvests by hand, after which the farmland has to grow again.
## Returns false if there is nothing ripe on [param hex].
func harvest(hex: Vector2i) -> bool:
	return _harvest(hex, false)


## Chops a fully grown forest by hand, after which it has to grow back.
func chop(hex: Vector2i) -> bool:
	return can_reach_forest(hex) and _chop(hex)


func is_ripe(hex: Vector2i) -> bool:
	return farmland.has(hex) and farmland[hex] >= 1.0


## Food one harvest gives, or would give if [param hex] were farmland.
func get_food_per_harvest(hex: Vector2i) -> int:
	var basic_food: float = balance.get_soil_food(_terrain.soil[hex])
	if is_by_mountain(hex):
		basic_food += get_discovery_effect(DiscoveryDefinition.Effect.MOUNTAIN_FIELD_FOOD)
	basic_food += get_landmark_strength(hex, LandmarkDefinition.Effect.FIELD_FOOD)
	return roundi(basic_food * (1.0 + _get_bonus(ResearchDefinition.Effect.SOIL_YIELD)))


## Forests can only be worked by hand within reach of a lumber camp.
func can_reach_forest(hex: Vector2i) -> bool:
	return forests.has(hex) and _is_in_reach_of(lumber_camps.keys(), hex, balance.camp_reach)


# --- Sight ---

func reveal_around(center: Vector2i, radius: int) -> void:
	for hex in HexMath.hexes_in_range(center, radius):
		if _terrain.has_hex(hex) and not revealed.has(hex):
			revealed[hex] = true
			if landmarks.has(hex):
				_on_landmark_found(hex)


func _reveal_from_everything() -> void:
	reveal_around(settlement_hex, balance.settlement_sight)
	for hex in farmland:
		reveal_around(hex, balance.farmland_sight)
	for outposts: Dictionary in [farmsteads, lumber_camps, hunting_cabins, mines]:
		for hex: Vector2i in outposts:
			reveal_around(hex, balance.outpost_sight)
	for village: Dictionary in [huts, craft_buildings, storehouses]:
		for hex: Vector2i in village:
			reveal_around(hex, balance.village_sight)


# --- Ruins ---

## Someone has to go and look, so exploring needs a first worker.
func can_explore_ruins() -> bool:
	return worker_count > 0


func get_ruins_food() -> int:
	return _scaled_cost(balance.ruins_food, balance.ruins_reward_growth, ruins_explored_count)


func get_ruins_wood() -> int:
	return _scaled_cost(balance.ruins_wood, balance.ruins_reward_growth, ruins_explored_count)


func get_ruins_knowledge() -> int:
	return _scaled_cost(balance.ruins_knowledge, balance.ruins_reward_growth, ruins_explored_count)


func explore_ruins(hex: Vector2i) -> bool:
	if not ruins.has(hex) or not revealed.has(hex) or not can_explore_ruins():
		return false
	ruins.erase(hex)
	add_to_stock(&"food", get_ruins_food())
	add_to_stock(&"wood", get_ruins_wood())
	_add_knowledge(get_ruins_knowledge())
	ruins_explored_count += 1
	reveal_around(hex, balance.ruins_sight)
	are_lumber_camps_unlocked = true
	ruins_explored.emit(hex)
	changed.emit()
	return true


# --- Caves and mines ---

## Caves the player can see but nobody has explored yet.
func get_unexplored_caves() -> Array[Vector2i]:
	return _caves.keys().filter(is_unexplored_cave)


func is_unexplored_cave(hex: Vector2i) -> bool:
	return _caves.has(hex) and revealed.has(hex) and not explored_caves.has(hex)


func get_cave_cost() -> int:
	return _scaled_cost(balance.cave_base_cost, balance.mining_cost_growth, explored_caves.size())


func get_cave_materials() -> Dictionary[CraftBuildingDefinition, int]:
	return _get_equipment(balance.cave_base_equipment, explored_caves.size())


func can_explore_cave(hex: Vector2i) -> bool:
	return is_unexplored_cave(hex) and food >= get_cave_cost() \
			and _has_products(get_cave_materials())


func explore_cave(hex: Vector2i) -> bool:
	if not can_explore_cave(hex):
		return false
	var materials := get_cave_materials()
	food -= get_cave_cost()
	_spend_products(materials)
	explored_caves[hex] = _caves[hex]
	_add_knowledge(balance.cave_knowledge)
	cave_explored.emit(hex)
	changed.emit()
	return true


## A prospector's work: explored without its price, but it teaches as usual.
func explore_cave_for_free(hex: Vector2i) -> void:
	if not _caves.has(hex) or explored_caves.has(hex):
		return
	explored_caves[hex] = _caves[hex]
	_add_knowledge(balance.cave_knowledge)
	cave_explored.emit(hex)
	changed.emit()


func get_cave_hexes() -> Array[Vector2i]:
	return _caves.keys()


## A pilgrim's blessing, replacing any earlier one.
func bless(amount: float, seconds: float) -> void:
	blessing = amount
	blessing_seconds_left = seconds
	changed.emit()


func is_mine_site(hex: Vector2i) -> bool:
	return explored_caves.has(hex) and not mines.has(hex)


func get_mine_cost() -> int:
	return _scaled_cost(balance.mine_base_cost, balance.mining_cost_growth, mines.size())


func get_mine_wood_cost() -> int:
	return _get_wood_price(_scaled_cost(
			balance.mine_base_wood_cost, balance.mining_cost_growth, mines.size()))


## Miners need equipment for every mine, besides the usual building materials.
func get_mine_materials() -> Dictionary[CraftBuildingDefinition, int]:
	var result := _get_equipment(balance.mine_base_equipment, mines.size())
	var materials := get_materials(ResearchDefinition.Place.MINES)
	for definition in materials:
		result[definition] = result.get(definition, 0) + materials[definition]
	return result


func _get_equipment(base: int, owned: int) -> Dictionary[CraftBuildingDefinition, int]:
	if balance.mining_equipment == null:
		return {}
	return {balance.mining_equipment: _scaled_cost(base, balance.mining_cost_growth, owned)}


func can_build_mine(hex: Vector2i) -> bool:
	var materials := get_mine_materials()
	return is_mine_site(hex) and food >= get_mine_cost() and wood >= get_mine_wood_cost() \
			and _has_products(materials)


func build_mine(hex: Vector2i) -> bool:
	if not can_build_mine(hex):
		return false
	var materials := get_mine_materials()
	_pay_for(hex, get_mine_cost(), get_mine_wood_cost(), materials)
	mines[hex] = Mine.new(explored_caves[hex])
	# An old delve was dug deep long ago.
	if landmarks.has(hex) and landmarks[hex].effect == LandmarkDefinition.Effect.OLD_DELVE \
			and not balance.mine_tiers.is_empty():
		mines[hex].level = 1
		mines[hex].second_mineral = _find_second_mineral(hex)
	reveal_around(hex, balance.outpost_sight)
	_are_ways_old = true
	changed.emit()
	return true


func is_mineral_discovered(mineral: MineralDefinition) -> bool:
	return explored_caves.values().has(mineral) or mines.values().any(
			func(mine: Mine) -> bool: return mine.second_mineral == mineral)


func get_mineral_count(mineral: MineralDefinition) -> int:
	return _minerals.get(mineral, 0)


# --- Farmsteads ---

## Farmland only grows on its own within reach of a farmstead.
func has_farmstead_in_reach(hex: Vector2i) -> bool:
	return _is_in_reach_of(farmsteads.keys(), hex, get_farmstead_reach())


func get_farmstead_cost() -> int:
	if farmsteads.is_empty():
		return balance.first_farmstead_cost
	return _scaled_cost(
			balance.farmstead_base_cost, balance.farmstead_cost_growth, farmsteads.size() - 1)


func get_farmstead_wood_cost() -> int:
	return _scaled_wood_cost(
			balance.farmstead_base_wood_cost, balance.farmstead_cost_growth, farmsteads.size())


func can_afford_farmstead() -> bool:
	return food >= get_farmstead_cost() and wood >= get_farmstead_wood_cost() \
			and _has_products(get_materials(ResearchDefinition.Place.FARMSTEADS))


## Open ground anywhere, except that the first farmstead has to reach the
## starting field, or it would have nothing to do.
func can_place_farmstead(hex: Vector2i) -> bool:
	if not _is_free(hex) or forests.has(hex):
		return false
	return not farmsteads.is_empty() \
			or _is_in_reach_of(farmland.keys(), hex, get_farmstead_reach())


func get_farmstead_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_farmstead)


func buy_farmstead_at(hex: Vector2i) -> bool:
	if not can_afford_farmstead() or not can_place_farmstead(hex):
		return false
	_pay_for(hex, get_farmstead_cost(), get_farmstead_wood_cost(),
			get_materials(ResearchDefinition.Place.FARMSTEADS))
	farmsteads[hex] = GatheringPlace.new()
	reveal_around(hex, balance.outpost_sight)
	_are_ways_old = true
	changed.emit()
	return true


## Fields that workers at a farmstead on [param farmstead_hex] harvest.
func get_fields_in_farmstead_reach(farmstead_hex: Vector2i) -> Array[Vector2i]:
	return HexMath.hexes_in_range(farmstead_hex, get_farmstead_reach()).filter(
			func(hex: Vector2i) -> bool: return farmland.has(hex))


# --- Farmland ---

## Free hexes next to any farmstead or farmland.
func get_expansion_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if farmsteads.is_empty():
		return result
	var seen: Dictionary[Vector2i, bool] = {}
	var owned := farmsteads.keys()
	owned.append_array(farmland.keys())
	for hex in owned:
		for neighbor in HexMath.neighbors(hex):
			if seen.has(neighbor):
				continue
			seen[neighbor] = true
			if _is_free(neighbor):
				result.append(neighbor)
	return result


## The price follows the average number of fields per farmstead, so crowding one
## farmstead is expensive. Every farmstead also raises the price of all further
## farmland, or new ones would keep making fields cheap until the map is full.
func get_farmland_cost() -> int:
	var farmstead_count := maxi(farmsteads.size(), 1)
	var fields_per_farmstead := (farmland.size() - 1.0) / farmstead_count
	var farmstead_factor := pow(balance.farmland_cost_per_farmstead, farmstead_count - 1)
	return ceili(minf(MAX_COST, farmstead_factor * _scaled_cost(
			balance.farmland_base_cost, balance.farmland_cost_growth, fields_per_farmstead)))


func can_buy_farmland() -> bool:
	return food >= get_farmland_cost() and not get_expansion_hexes().is_empty()


## Turns a free hex into farmland. A forest standing there is cleared for good
## and gives wood, less if it was still growing back.
func buy_farmland_at(hex: Vector2i) -> bool:
	if not can_buy_farmland() or not get_expansion_hexes().has(hex):
		return false
	_pay_for(hex, get_farmland_cost(), 0, {})
	farmland[hex] = 0.0
	reveal_around(hex, balance.farmland_sight)
	_are_ways_old = true
	_clear_forest(hex)
	changed.emit()
	return true


# --- Workers ---

func get_worker_cost() -> int:
	var full_price := _scaled_cost(
			balance.worker_base_cost, balance.worker_cost_growth, worker_count)
	return ceili(full_price / (1.0 + _get_bonus(ResearchDefinition.Effect.WORKER_PRICE)))


## How many workers the camp and all homes have room for.
func get_housing() -> int:
	var housing := balance.settlement_housing
	for hex in huts:
		housing += get_home_housing(huts[hex])
	return housing


func can_hire_worker() -> bool:
	return not farmsteads.is_empty() and worker_count < get_housing() \
			and food >= get_worker_cost()


## New workers are idle until they are assigned to a workplace.
func hire_worker() -> bool:
	if not can_hire_worker():
		return false
	food -= get_worker_cost()
	worker_count += 1
	changed.emit()
	return true


## The building on a hex that workers can be assigned to, or null.
func get_workplace(hex: Vector2i) -> Workplace:
	if farmsteads.has(hex):
		return farmsteads[hex]
	if craft_buildings.has(hex):
		return craft_buildings[hex]
	if mines.has(hex):
		return mines[hex]
	if hunting_cabins.has(hex):
		return hunting_cabins[hex]
	return lumber_camps.get(hex)


func assign_worker(hex: Vector2i) -> bool:
	var workplace := get_workplace(hex)
	if workplace == null or idle_worker_count == 0:
		return false
	workplace.worker_count += 1
	if workplace is GatheringPlace:
		# A full cooldown means moving workers around gains nothing.
		workplace.cooldowns.append(get_harvest_seconds() if farmsteads.has(hex)
				else balance.hunt_seconds if hunting_cabins.has(hex) else get_chop_seconds())
	changed.emit()
	return true


func unassign_worker(hex: Vector2i) -> bool:
	var workplace := get_workplace(hex)
	if workplace == null or workplace.worker_count == 0:
		return false
	workplace.worker_count -= 1
	if workplace is GatheringPlace:
		workplace.cooldowns.pop_back()
	changed.emit()
	return true


## What a workplace makes per minute with its current workers and their current
## speed, at most what its carrier can take away. Assumes it never waits for
## ingredients and shares its land with no other building.
func get_output_per_minute(hex: Vector2i) -> float:
	var made := get_made_per_minute(hex)
	return made if not get_outposts().has(hex) else minf(made, get_carried_per_minute(hex))


## What a workplace makes per minute, whether or not its carrier keeps up.
func get_made_per_minute(hex: Vector2i) -> float:
	var workers := get_workplace(hex).worker_count * get_work_speed() * get_upgrade_factor(hex)
	if mines.has(hex):
		return workers * 60.0 / get_mining_seconds(mines[hex].mineral)
	if craft_buildings.has(hex):
		return workers * 60.0 / get_craft_seconds(craft_buildings[hex].definition) \
				* get_products_per_batch(hex)
	if farmsteads.has(hex):
		var food_grown := 0.0
		var fields := get_fields_in_farmstead_reach(hex)
		for field in fields:
			food_grown += get_food_per_harvest(field) * 60.0 / get_field_grow_seconds(field)
		var fields_grown := 0.0
		for field in fields:
			fields_grown += 1.0 / get_field_grow_seconds(field)
		var fields_gathered := workers * get_fields_per_trip(hex) / get_harvest_seconds()
		return 0.0 if fields.is_empty() else food_grown * minf(fields_gathered / fields_grown, 1.0)
	if hunting_cabins.has(hex):
		return minf(get_game_growth_per_second(hex), workers / balance.hunt_seconds) \
				* balance.food_per_animal * 60.0
	var trees_grown := 0.0
	for forest in get_forests_in_camp_reach(hex):
		trees_grown += 1.0 / get_forest_regrow_seconds(forest)
	return minf(trees_grown, workers / get_chop_seconds()) * get_wood_per_chop() * 60.0


## How many workers it takes to gather everything that grows around a farmstead
## or lumber camp. More than that would stand around waiting. Mines and craft
## buildings can use any number.
func get_useful_worker_count(hex: Vector2i) -> int:
	if farmsteads.has(hex):
		var ripening_per_second := 0.0
		for field in get_fields_in_farmstead_reach(hex):
			ripening_per_second += 1.0 / get_field_grow_seconds(field)
		return ceili(ripening_per_second * get_harvest_seconds() / get_fields_per_trip(hex)
				/ get_upgrade_factor(hex))
	if hunting_cabins.has(hex):
		return ceili(get_game_growth_per_second(hex) * balance.hunt_seconds
				/ get_upgrade_factor(hex))
	var chops_per_second := 0.0
	for forest in get_forests_in_camp_reach(hex):
		chops_per_second += 1.0 / get_forest_regrow_seconds(forest)
	return ceili(chops_per_second * get_chop_seconds() / get_upgrade_factor(hex))


# --- Huts ---

## Huts need wood, so they come after the first lumber camp.
func are_huts_unlocked() -> bool:
	return not lumber_camps.is_empty()


func get_hut_cost() -> int:
	return _scaled_cost(balance.hut_base_cost, balance.hut_cost_growth, huts.size())


func get_hut_wood_cost() -> int:
	return _get_wood_price(
			_scaled_cost(balance.hut_base_wood_cost, balance.hut_cost_growth, huts.size()))


func can_afford_hut() -> bool:
	return are_huts_unlocked() and food >= get_hut_cost() and wood >= get_hut_wood_cost() \
			and _has_products(get_materials(ResearchDefinition.Place.HOMES))


## The village grows outward: huts and craft buildings touch the camp or each
## other. Trees in the way are cleared, so a forest can't box the village in.
func can_place_in_village(hex: Vector2i) -> bool:
	if not _is_free(hex):
		return false
	for neighbor in HexMath.neighbors(hex):
		if is_town(neighbor):
			return true
	return false


func get_village_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_in_village)


func buy_hut_at(hex: Vector2i) -> bool:
	if not can_afford_hut() or not can_place_in_village(hex):
		return false
	_pay_for(hex, get_hut_cost(), get_hut_wood_cost(),
			get_materials(ResearchDefinition.Place.HOMES))
	huts[hex] = 0
	reveal_around(hex, balance.village_sight)
	_are_ways_old = true
	_clear_forest(hex)
	changed.emit()
	return true


# --- Needs of homes ---

## What a home uses per minute, by ingredient. Level 0 is a plain hut. Extra
## room from research raises the needs along with it.
##
## Wood and minerals are fuel; see get_home_needs_at for a particular place.
func get_home_needs(level: int) -> Dictionary:
	var needs := balance.hut_needs if level == 0 else balance.homes[level - 1].needs
	if needs == null:
		return {}
	var basic_room := balance.hut_housing if level == 0 else balance.homes[level - 1].housing
	var room_factor := float(get_home_housing(level)) / basic_room
	var result := needs.get_per_minute()
	var food_factor := maxf(1.0 - get_discovery_effect(DiscoveryDefinition.Effect.FOOD_NEEDS), 0.0)
	for ingredient: Variant in result:
		result[ingredient] *= room_factor
		if ingredient is StringName and ingredient == &"food":
			result[ingredient] *= food_factor
	return result


## What a home of [param level] on [param hex] uses per minute, by ingredient.
## Cold land and lonely homes burn more fuel.
func get_home_needs_at(hex: Vector2i, level: int) -> Dictionary:
	var needs := get_home_needs(level)
	var heating := get_heating_factor(hex)
	for ingredient: Variant in needs:
		if ingredient is MineralDefinition or (ingredient is StringName and ingredient == &"wood"):
			needs[ingredient] *= heating
	return needs


## What all homes together use per minute, by ingredient.
func get_all_home_needs() -> Dictionary:
	var result := {}
	for hex in huts:
		var needs := get_home_needs_at(hex, huts[hex])
		for ingredient: Variant in needs:
			result[ingredient] = result.get(ingredient, 0.0) + needs[ingredient]
	return result


## How well homes of a level are supplied, from 0.0 to 1.0. Everything they need
## counts the same.
func get_home_share(level: int) -> float:
	var needs := get_home_needs(level)
	if needs.is_empty():
		return 1.0
	var total := 0.0
	for ingredient: Variant in needs:
		total += home_supply.get_share(ingredient)
	return total / needs.size()


## What homes have been missing lately.
func get_missing_home_needs() -> Array:
	return get_all_home_needs().keys().filter(func(ingredient: Variant) -> bool:
		return home_supply.get_share(ingredient) < 0.95)


## Workers are slower when their homes lack something, but never stop. Nobody
## lives in a particular home, so everyone shares the loss.
func get_work_speed() -> float:
	var badly_housed := 0.0
	for level: int in huts.values():
		badly_housed += get_home_housing(level) * (1.0 - get_home_share(level))
	return 1.0 - balance.shortage_slowdown * badly_housed / get_housing()


## Homes take what they need for [param seconds] before anything is crafted.
func supply_homes(seconds: float) -> void:
	var needs := get_all_home_needs()
	if needs.is_empty():
		return
	home_supply.consume(needs, seconds, get_stock, func(ingredient: Variant, amount: int) -> void:
		set_stock(ingredient, get_stock(ingredient) - amount))
	changed.emit()


## What crafts have to leave in stock for the homes, by ingredient.
func get_home_reserve() -> Dictionary:
	var result := {}
	var needs := get_all_home_needs()
	for ingredient: Variant in needs:
		result[ingredient] = ceili(needs[ingredient] * balance.home_reserve_minutes)
	return result


# --- Better buildings ---

## How good the building on a hex is. 0 is the plain one.
func get_building_level(hex: Vector2i) -> int:
	if huts.has(hex):
		return huts[hex]
	var workplace := get_workplace(hex)
	return 0 if workplace == null else workplace.level


## The better version a building has been rebuilt into, or null if it is plain.
func get_current_tier(hex: Vector2i) -> BuildingTier:
	var level := get_building_level(hex)
	return null if level == 0 else _get_tiers(hex)[level - 1]


## What the building on a hex can be rebuilt into next, or null. Versions that
## need products nobody makes yet are not known.
func get_next_tier(hex: Vector2i) -> BuildingTier:
	var tiers := _get_tiers(hex)
	var level := get_building_level(hex)
	if level >= tiers.size() or not _is_tier_known(tiers[level]):
		return null
	return tiers[level]


func are_tiers_unlocked() -> bool:
	return get_improvable_kinds().any(func(tiers: Array) -> bool:
		return not tiers.is_empty() and _is_tier_known(tiers[0]))


## The list of better versions for every kind of building that stands somewhere.
func get_improvable_kinds() -> Array[Array]:
	var kinds: Array[Array] = []
	for buildings: Dictionary in [huts, farmsteads, lumber_camps, mines, craft_buildings]:
		for hex: Vector2i in buildings:
			var tiers: Array = _get_tiers(hex)
			if not kinds.has(tiers):
				kinds.append(tiers)
	return kinds


func get_tier_food_cost(tier: BuildingTier) -> int:
	return _scaled_cost(tier.food_cost, tier.cost_growth, _count_tier(tier))


func get_tier_wood_cost(tier: BuildingTier) -> int:
	return _get_wood_price(_scaled_cost(tier.wood_cost, tier.cost_growth, _count_tier(tier)))


func get_tier_product_cost(tier: BuildingTier, product: CraftBuildingDefinition) -> int:
	return _scaled_cost(tier.product_costs[product], tier.cost_growth, _count_tier(tier))


func can_improve(hex: Vector2i) -> bool:
	var tier := get_next_tier(hex)
	if tier == null or food < get_tier_food_cost(tier) or wood < get_tier_wood_cost(tier):
		return false
	for product in tier.product_costs:
		if get_product_count(product) < get_tier_product_cost(tier, product):
			return false
	return true


func get_improvable_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for buildings: Dictionary in [huts, farmsteads, lumber_camps, mines, craft_buildings]:
		for hex: Vector2i in buildings:
			if can_improve(hex):
				result.append(hex)
	return result


func improve(hex: Vector2i) -> bool:
	if not can_improve(hex):
		return false
	var tier := get_next_tier(hex)
	var products: Dictionary[CraftBuildingDefinition, int] = {}
	for product in tier.product_costs:
		products[product] = get_tier_product_cost(tier, product)
	_pay_for(hex, get_tier_food_cost(tier), get_tier_wood_cost(tier), products)
	if huts.has(hex):
		huts[hex] += 1
	else:
		get_workplace(hex).level += 1
	if mines.has(hex) and mines[hex].second_mineral == null:
		mines[hex].second_mineral = _find_second_mineral(hex)
	changed.emit()
	return true


## How well a workplace does something special, or [param plain] if it is not
## good enough for it.
func get_ability(hex: Vector2i, ability: WorkplaceTier.Ability, plain: float) -> float:
	var tiers := _get_tiers(hex)
	for level in range(mini(get_building_level(hex), tiers.size()), 0, -1):
		var tier: WorkplaceTier = tiers[level - 1]
		if tier.ability == ability:
			return tier.amount
	return plain


func get_fields_per_trip(farmstead_hex: Vector2i) -> int:
	return roundi(get_ability(farmstead_hex, WorkplaceTier.Ability.FIELDS_PER_TRIP, 1.0))


func get_products_per_batch(craft_hex: Vector2i) -> int:
	return roundi(get_ability(craft_hex, WorkplaceTier.Ability.PRODUCTS_PER_BATCH, 1.0))


## Pieces of its second mineral a mine digs up with each piece of its first.
func get_second_mineral_share(mine_hex: Vector2i) -> float:
	if mines[mine_hex].second_mineral == null:
		return 0.0
	return get_ability(mine_hex, WorkplaceTier.Ability.SECOND_MINERAL, 0.0)


## The best lumber camp in reach decides how fast a forest grows back.
func get_forest_regrow_seconds(forest_hex: Vector2i) -> float:
	var speed := 1.0
	for camp_hex in lumber_camps:
		if lumber_camps[camp_hex].level > 0 \
				and HexMath.distance(camp_hex, forest_hex) <= balance.camp_reach:
			speed = maxf(speed,
					get_ability(camp_hex, WorkplaceTier.Ability.FOREST_REGROWTH, 1.0))
	return balance.forest_regrow_seconds / speed \
			/ maxf(get_landmark_strength(forest_hex, LandmarkDefinition.Effect.FAST_FORESTS), 1.0)


func _get_tiers(hex: Vector2i) -> Array:
	if huts.has(hex):
		return balance.homes
	if farmsteads.has(hex):
		return balance.farmstead_tiers
	if lumber_camps.has(hex):
		return balance.lumber_camp_tiers
	if mines.has(hex):
		return balance.mine_tiers
	if craft_buildings.has(hex):
		return balance.get_craft_building_tiers(craft_buildings[hex].definition)
	return []


func _is_tier_known(tier: BuildingTier) -> bool:
	return is_discovered(tier.discovery) and tier.product_costs.keys().all(func(product: CraftBuildingDefinition) -> bool:
		return count_craft_buildings(product) > 0)


# Buildings that are this good or better already.
func _count_tier(tier: BuildingTier) -> int:
	var count := 0
	for buildings: Dictionary in [huts, farmsteads, lumber_camps, mines, craft_buildings]:
		for hex: Vector2i in buildings:
			var tiers := _get_tiers(hex)
			for level in get_building_level(hex):
				if tiers[level] == tier:
					count += 1
	return count


# Nobody knows beforehand what lies deeper. Deriving it from the place instead
# of drawing it means reloading a save can't change it.
func _find_second_mineral(hex: Vector2i) -> MineralDefinition:
	var others := balance.minerals.filter(func(mineral: MineralDefinition) -> bool:
		return mineral != mines[hex].mineral)
	if others.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([hex, settlement_hex])
	var weights := PackedFloat32Array()
	for mineral: MineralDefinition in others:
		weights.append(mineral.weight)
	return others[rng.rand_weighted(weights)]


# --- Craft buildings ---

## The village needs its first hut before anyone specializes in a craft.
func are_craft_buildings_unlocked() -> bool:
	return not huts.is_empty()


## Nobody builds a smelter before finding ore.
func is_craft_known(definition: CraftBuildingDefinition) -> bool:
	return are_craft_buildings_unlocked() and is_discovered(definition.discovery) \
			and definition.minerals_per_product.keys().all(is_mineral_discovered)


func count_craft_buildings(definition: CraftBuildingDefinition) -> int:
	return craft_buildings.values().filter(func(building: CraftBuilding) -> bool:
		return building.definition == definition).size()


func get_craft_building_cost(definition: CraftBuildingDefinition) -> int:
	return _scaled_cost(definition.base_food_cost, definition.cost_growth,
			count_craft_buildings(definition))


func get_craft_building_wood_cost(definition: CraftBuildingDefinition) -> int:
	return _get_wood_price(_scaled_cost(definition.base_wood_cost, definition.cost_growth,
			count_craft_buildings(definition)))


func can_afford_craft_building(definition: CraftBuildingDefinition) -> bool:
	return is_craft_known(definition) and food >= get_craft_building_cost(definition) \
			and wood >= get_craft_building_wood_cost(definition) \
			and _has_products(
					get_materials(ResearchDefinition.Place.CRAFT_BUILDINGS, definition))


## In the village, or once supply routes are known also on open ground
## anywhere. Out there it has a carrier of its own, which takes its products to
## the camp and brings back what it lacks.
func can_place_craft_building(hex: Vector2i) -> bool:
	return can_place_in_village(hex) \
			or (is_routing_known() and _is_free(hex) and not forests.has(hex))


func get_craft_building_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_craft_building)


func buy_craft_building_at(hex: Vector2i, definition: CraftBuildingDefinition) -> bool:
	if not can_afford_craft_building(definition) or not can_place_craft_building(hex):
		return false
	var is_remote := not can_place_in_village(hex)
	_pay_for(hex, get_craft_building_cost(definition), get_craft_building_wood_cost(definition),
			get_materials(ResearchDefinition.Place.CRAFT_BUILDINGS, definition))
	craft_buildings[hex] = CraftBuilding.new(definition)
	craft_buildings[hex].is_remote = is_remote
	reveal_around(hex, balance.village_sight)
	_are_ways_old = true
	_clear_forest(hex)
	changed.emit()
	return true


## How many of a building's products are in stock.
func get_product_count(definition: CraftBuildingDefinition) -> int:
	return _products.get(definition, 0)


func count_craft_workers(definition: CraftBuildingDefinition) -> int:
	var count := 0
	for building: CraftBuilding in craft_buildings.values():
		if building.definition == definition:
			count += building.worker_count
	return count


## Sends an idle worker to the building of this kind that has the fewest.
func assign_craft_worker(definition: CraftBuildingDefinition) -> bool:
	var hexes := _get_craft_hexes_by_workers(definition)
	return not hexes.is_empty() and assign_worker(hexes.front())


func unassign_craft_worker(definition: CraftBuildingDefinition) -> bool:
	var hexes := _get_craft_hexes_by_workers(definition)
	return not hexes.is_empty() and unassign_worker(hexes.back())


## Whether a craft building has everything its next product needs, without
## touching what homes need soon, and room for what it makes.
func can_craft(hex: Vector2i) -> bool:
	var building := craft_buildings[hex]
	var definition := building.definition
	var room: int = get_store_capacity() - building.store.get(definition, 0) if building.is_remote \
			else get_room(definition)
	if room < get_products_per_batch(hex):
		return false
	var ingredients := get_ingredients(definition)
	var reserve := get_home_reserve()
	return ingredients.keys().all(func(ingredient: Variant) -> bool:
		return _get_available(hex, ingredient, reserve) >= ingredients[ingredient])


## What a craft building can use of an ingredient: what was brought to it, and
## in the village also the camp's stock beyond what is kept for others.
func _get_available(hex: Vector2i, ingredient: Variant, reserved: Dictionary) -> int:
	var building := craft_buildings[hex]
	var here: int = building.store.get(ingredient, 0)
	if building.is_remote:
		return here
	return here + maxi(get_stock(ingredient) - reserved.get(ingredient, 0), 0)


# --- Carriers and roads ---

## Buildings whose goods are carried to the camp or to a craft building.
func get_outposts() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for places: Dictionary in [farmsteads, lumber_camps, hunting_cabins, mines]:
		result.append_array(places.keys())
	return result


## Everything with a carrier: outposts and craft buildings out of town.
func get_carrier_hexes() -> Array[Vector2i]:
	var result := get_outposts()
	for hex in craft_buildings:
		if craft_buildings[hex].is_remote:
			result.append(hex)
	return result


func is_routing_known() -> bool:
	return balance.routing != null and is_discovered(balance.routing)


## What a gathering building makes: food, wood or its minerals.
func get_made_ingredients(hex: Vector2i) -> Array:
	if farmsteads.has(hex) or hunting_cabins.has(hex):
		return [&"food"]
	if lumber_camps.has(hex):
		return [&"wood"]
	if mines.has(hex):
		var result: Array = [mines[hex].mineral]
		if get_second_mineral_share(hex) > 0.0:
			result.append(mines[hex].second_mineral)
		return result
	return []


func can_set_route(hex: Vector2i) -> bool:
	return is_routing_known() and get_outposts().has(hex)


## Whether a gathering building sends to the nearest building that uses its
## goods instead of to the camp.
func sends_to_production(hex: Vector2i) -> bool:
	return get_outposts().has(hex) and get_workplace(hex).to_production


func set_sends_to_production(hex: Vector2i, to_production: bool) -> bool:
	if not can_set_route(hex):
		return false
	get_workplace(hex).to_production = to_production
	_are_ways_old = true
	changed.emit()
	return true


## The craft building a gathering building supplies, or NO_TARGET if it sends
## everything to the camp.
func get_route_target(hex: Vector2i) -> Vector2i:
	if _are_ways_old:
		find_ways()
	var place := get_workplace(hex)
	return NO_TARGET if place == null else place.target


## Gathering buildings within reach of a craft building that make something it
## uses and don't send to it yet.
func get_routable_suppliers(craft_hex: Vector2i) -> Array[Vector2i]:
	if not is_routing_known() or not craft_buildings.has(craft_hex):
		return []
	var ingredients := get_ingredients(craft_buildings[craft_hex].definition)
	return get_outposts().filter(func(hex: Vector2i) -> bool:
		return HexMath.distance(hex, craft_hex) <= balance.route_reach \
				and not get_workplace(hex).to_production \
				and get_made_ingredients(hex).any(
					func(ingredient: Variant) -> bool: return ingredients.has(ingredient)))


## Switches every building from get_routable_suppliers to production at once.
func route_suppliers_to(craft_hex: Vector2i) -> int:
	var suppliers := get_routable_suppliers(craft_hex)
	for hex in suppliers:
		get_workplace(hex).to_production = true
	if not suppliers.is_empty():
		_are_ways_old = true
		changed.emit()
	return suppliers.size()


## Gathering buildings that send to a craft building.
func get_suppliers(craft_hex: Vector2i) -> Array[Vector2i]:
	if _are_ways_old:
		find_ways()
	return get_outposts().filter(func(hex: Vector2i) -> bool:
		return get_workplace(hex).target == craft_hex)


## How much more of an ingredient a craft building takes in, counting what
## carriers are already bringing.
func get_input_room(craft_hex: Vector2i, ingredient: Variant) -> int:
	var room: int = get_store_capacity() - craft_buildings[craft_hex].store.get(ingredient, 0)
	for hex in get_outposts():
		var place := get_workplace(hex)
		if place.target == craft_hex and place.carrier.to_target:
			room -= place.carrier.load.get(ingredient, 0)
	return maxi(room, 0)


func get_carrier_load() -> int:
	return roundi(balance.carrier_load * (1.0 + _get_bonus(ResearchDefinition.Effect.CARRIER_LOAD)))


## Hexes per second on open land.
func get_carrier_speed() -> float:
	return balance.carrier_speed * (1.0 + _get_bonus(ResearchDefinition.Effect.CARRIER_SPEED))


func get_store_capacity() -> int:
	return get_carrier_load() * balance.store_loads


## Goods waiting at an outpost, or products waiting at a craft building.
func get_stored(hex: Vector2i) -> int:
	if craft_buildings.has(hex):
		return craft_buildings[hex].store.get(craft_buildings[hex].definition, 0)
	var total := 0
	for amount: int in get_workplace(hex).store.values():
		total += amount
	return total


## What the carrier of an outpost can take to the camp per minute.
func get_carried_per_minute(hex: Vector2i) -> float:
	if _are_ways_old:
		find_ways()
	var place := get_workplace(hex)
	if place.way.is_empty():
		return 0.0
	return get_carrier_load() * 60.0 / maxf(2.0 * place.trip_seconds, 0.001)


## Everything waiting at outposts or carried, by ingredient: to the camp, to
## craft buildings, and products of craft buildings out of town.
func get_goods_on_the_way() -> Dictionary:
	var result := {}
	for hex in get_carrier_hexes():
		var place := get_workplace(hex)
		var goods_lists: Array[Dictionary] = [place.store, place.carrier.load]
		if craft_buildings.has(hex):
			var product := craft_buildings[hex].definition
			goods_lists = [{product: place.store.get(product, 0)}]
			if place.carrier.phase == Carrier.Phase.GOING:
				goods_lists.append(place.carrier.load)
		for goods in goods_lists:
			for ingredient: Variant in goods:
				if goods[ingredient] > 0:
					result[ingredient] = result.get(ingredient, 0) + goods[ingredient]
	return result


## Where a carrier is: the way of its current trip and how far along it is,
## from 0.0 to 1.0. An empty way when it is at home.
func get_carrier_spot(hex: Vector2i) -> Dictionary:
	var place := get_workplace(hex)
	var carrier := place.carrier
	var way := _get_trip_way(place)
	if carrier.phase == Carrier.Phase.HOME or way.is_empty():
		return {"way": [] as Array[Vector2i], "along": 0.0}
	var left := clampf(carrier.seconds_left / _get_trip_seconds(place), 0.0, 1.0)
	return {"way": way, "along": 1.0 - left if carrier.phase == Carrier.Phase.GOING else left}


## Finds every carrier's way to the camp, and to the craft building it
## supplies, again. Happens on its own when needed.
func find_ways() -> void:
	_are_ways_old = false
	for hex in get_carrier_hexes():
		var place := get_workplace(hex)
		place.way = transport.find_way(hex, settlement_hex, _get_step_cost)
		place.trip_seconds = _get_way_seconds(place.way)
		place.target = NO_TARGET
		place.target_way = []
		place.target_trip_seconds = INF
		if not place.to_production or not get_outposts().has(hex):
			continue
		var made := get_made_ingredients(hex)
		for craft_hex in craft_buildings:
			var ingredients := get_ingredients(craft_buildings[craft_hex].definition)
			if not made.any(func(ingredient: Variant) -> bool: return ingredients.has(ingredient)):
				continue
			var step_cost := _get_step_cost_to.bind(craft_hex)
			var way := transport.find_way(hex, craft_hex, step_cost)
			var seconds := _get_way_seconds(way, step_cost)
			if seconds < place.target_trip_seconds:
				place.target = craft_hex
				place.target_way = way
				place.target_trip_seconds = seconds
		# A carrier on its way to a building that is gone takes its load to the camp.
	for hex in get_outposts():
		var place := get_workplace(hex)
		if place.carrier.to_target and place.target == NO_TARGET:
			place.carrier.to_target = false


func _get_way_seconds(way: Array[Vector2i], step_cost := _get_step_cost) -> float:
	if way.is_empty():
		return INF
	var cost := 0.0
	for step in way.slice(1):
		cost += step_cost.call(step)
	return cost / get_carrier_speed()


# A craft building out of town can't be walked through, but it can be walked to.
func _get_step_cost_to(hex: Vector2i, goal: Vector2i) -> float:
	return 1.0 if hex == goal else _get_step_cost(hex)


func _get_trip_way(place: Workplace) -> Array[Vector2i]:
	return place.target_way if place.carrier.to_target else place.way


func _get_trip_seconds(place: Workplace) -> float:
	return place.target_trip_seconds if place.carrier.to_target else place.trip_seconds


## Hands everything waiting or on the way to the camp at once. Used for time
## away, which works with averages.
##
## Time away also treats craft buildings out of town and supply routes as if
## everything went through the camp, so what lies in their stores goes there.
## A visiting traveller doesn't wait that long.
func deliver_everything() -> void:
	if visits.current != null:
		visits.leave_quietly(self)
		traveller_changed.emit()
	blessing = 0.0
	blessing_seconds_left = 0.0
	for hex in get_carrier_hexes():
		var place := get_workplace(hex)
		# Like a carrier arriving: what doesn't fit is lost.
		for goods: Dictionary in [place.store, place.carrier.load]:
			for ingredient: Variant in goods:
				add_to_stock(ingredient, goods[ingredient])
			goods.clear()
		place.carrier.phase = Carrier.Phase.HOME
		place.carrier.seconds_left = 0.0
		place.carrier.to_target = false
	for building in craft_buildings.values():
		for ingredient: Variant in building.store:
			add_to_stock(ingredient, building.store[ingredient])
		building.store.clear()
	changed.emit()


# Roads are cheap to walk, fields and forests dear, and only the town lets
# carriers pass through its buildings.
func _get_step_cost(hex: Vector2i) -> float:
	# The town is paved already.
	if is_town(hex):
		return 1.0 / balance.road_speed
	if not _terrain.soil.has(hex) or farmsteads.has(hex) or lumber_camps.has(hex) \
			or hunting_cabins.has(hex) \
			or mines.has(hex) or craft_buildings.has(hex):
		return INF
	if transport.roads.has(hex):
		return 1.0 / balance.road_speed
	if forests.has(hex) or farmland.has(hex):
		return balance.rough_step_cost
	return 1.0


func _has_room(hex: Vector2i) -> bool:
	return get_stored(hex) < get_store_capacity()


func _store(hex: Vector2i, ingredient: Variant, amount: int) -> void:
	var store := get_workplace(hex).store
	store[ingredient] = store.get(ingredient, 0) + amount


func _tick_carrier(hex: Vector2i, delta: float) -> void:
	var place := get_workplace(hex)
	var carrier := place.carrier
	if carrier.phase != Carrier.Phase.HOME:
		carrier.seconds_left -= delta
	while true:
		match carrier.phase:
			Carrier.Phase.HOME:
				if not _start_trip(hex, place):
					carrier.seconds_left = 0.0
					return
				carrier.phase = Carrier.Phase.GOING
				carrier.seconds_left = minf(carrier.seconds_left, 0.0) + _get_trip_seconds(place)
			Carrier.Phase.GOING:
				if carrier.seconds_left > 0.0:
					return
				_arrive(hex, place)
				_wear_way(place)
				carrier.phase = Carrier.Phase.RETURNING
				carrier.seconds_left += _get_trip_seconds(place)
				delivered.emit(hex)
				changed.emit()
			Carrier.Phase.RETURNING:
				if carrier.seconds_left > 0.0:
					return
				_wear_way(place)
				# A craft building's carrier brings back what it lacks.
				for ingredient: Variant in carrier.load:
					place.store[ingredient] = place.store.get(ingredient, 0) \
							+ carrier.load[ingredient]
				carrier.load = {}
				carrier.phase = Carrier.Phase.HOME


# Loads the carrier and picks where it goes. False if there is nothing to do.
func _start_trip(hex: Vector2i, place: Workplace) -> bool:
	var carrier := place.carrier
	carrier.to_target = false
	if craft_buildings.has(hex):
		var product := craft_buildings[hex].definition
		if place.way.is_empty() or (place.store.get(product, 0) == 0 and not _lacks_supplies(hex)):
			return false
		carrier.load = {}
		if place.store.get(product, 0) > 0:
			carrier.load[product] = mini(place.store[product], get_carrier_load())
			place.store[product] -= carrier.load[product]
		return true
	if place.store.is_empty():
		return false
	# Goods the craft building never takes, such as a deep mine's second mineral,
	# go to the camp once there is a full load of them, so they don't fill up the
	# store. They go first.
	var unused: Array = []
	if place.target != NO_TARGET:
		var ingredients := get_ingredients(craft_buildings[place.target].definition)
		unused = place.store.keys().filter(func(ingredient: Variant) -> bool:
			return not ingredients.has(ingredient))
	var unused_amount := 0
	for ingredient: Variant in unused:
		unused_amount += place.store[ingredient]
	if place.target != NO_TARGET and not place.target_way.is_empty() \
			and unused_amount < get_carrier_load():
		var load := _take_load_for(place, place.target)
		if not load.is_empty():
			carrier.load = load
			carrier.to_target = true
			return true
	# What the craft building can't take now goes to the camp.
	if place.way.is_empty():
		return false
	carrier.load = _take_load(place, unused)
	return true


func _arrive(hex: Vector2i, place: Workplace) -> void:
	var carrier := place.carrier
	if carrier.to_target and craft_buildings.has(place.target):
		var store := craft_buildings[place.target].store
		for ingredient: Variant in carrier.load:
			store[ingredient] = store.get(ingredient, 0) + carrier.load[ingredient]
	else:
		# What doesn't fit is lost. Waiting would also hold up everything else in
		# the load, such as the second mineral of a deep mine.
		for ingredient: Variant in carrier.load:
			add_to_stock(ingredient, carrier.load[ingredient])
	carrier.load = {}
	if craft_buildings.has(hex):
		carrier.load = _take_supplies(hex)


# What a craft building out of town is short of, as a full store would hold.
func _get_supplies_wanted(hex: Vector2i) -> Dictionary:
	var building := craft_buildings[hex]
	var result := {}
	for ingredient: Variant in get_ingredients(building.definition):
		var wanted: int = get_store_capacity() - building.store.get(ingredient, 0)
		if wanted > 0:
			result[ingredient] = wanted
	return result


# Whether a trip to the camp would bring anything back.
func _lacks_supplies(hex: Vector2i) -> bool:
	var reserve := get_home_reserve()
	var wanted := _get_supplies_wanted(hex)
	var ingredients := get_ingredients(craft_buildings[hex].definition)
	for ingredient: Variant in wanted:
		# Only worth a trip when the building can't make one more product anyway.
		if craft_buildings[hex].store.get(ingredient, 0) < ingredients[ingredient] \
				and get_stock(ingredient) - reserve.get(ingredient, 0) > 0:
			return true
	return false


# Takes from the camp what a craft building lacks, each ingredient getting the
# part of the load that fits how much of it a product uses.
func _take_supplies(hex: Vector2i) -> Dictionary:
	var ingredients := get_ingredients(craft_buildings[hex].definition)
	var total := 0
	for amount: int in ingredients.values():
		total += amount
	var reserve := get_home_reserve()
	var wanted := _get_supplies_wanted(hex)
	var load := {}
	for ingredient: Variant in wanted:
		var share := floori(get_carrier_load() * float(ingredients[ingredient]) / total)
		var amount := mini(mini(wanted[ingredient], maxi(share, 1)),
				get_stock(ingredient) - reserve.get(ingredient, 0))
		if amount > 0:
			set_stock(ingredient, get_stock(ingredient) - amount)
			load[ingredient] = amount
	return load


# The buildings at both ends and the town never turn into road.
func _wear_way(place: Workplace) -> void:
	var way := _get_trip_way(place)
	var outside_town := way.slice(1, way.size() - 1).filter(
			func(hex: Vector2i) -> bool: return not is_town(hex))
	if not outside_town.is_empty():
		transport.wear(outside_town)


# Takes a load from the store, the ingredients in [param first] before the rest.
func _take_load(place: Workplace, first: Array = []) -> Dictionary:
	var load := {}
	var room := get_carrier_load()
	var order := first.duplicate()
	for ingredient: Variant in place.store.keys():
		if not order.has(ingredient):
			order.append(ingredient)
	for ingredient: Variant in order:
		var amount: int = mini(place.store[ingredient], room)
		load[ingredient] = amount
		room -= amount
		place.store[ingredient] -= amount
		if place.store[ingredient] == 0:
			place.store.erase(ingredient)
		if room == 0:
			break
	return load


# Takes what the craft building on [param craft_hex] uses and has room for.
func _take_load_for(place: Workplace, craft_hex: Vector2i) -> Dictionary:
	var ingredients := get_ingredients(craft_buildings[craft_hex].definition)
	var load := {}
	var room := get_carrier_load()
	for ingredient: Variant in place.store.keys():
		if not ingredients.has(ingredient):
			continue
		var amount: int = mini(mini(place.store[ingredient], room),
				get_input_room(craft_hex, ingredient))
		if amount <= 0:
			continue
		load[ingredient] = amount
		room -= amount
		place.store[ingredient] -= amount
		if place.store[ingredient] == 0:
			place.store.erase(ingredient)
		if room == 0:
			break
	return load


# Village craft buildings that hold goods brought by supply routes.
func _get_supplied_craft_hexes() -> Array[Vector2i]:
	return craft_buildings.keys().filter(func(hex: Vector2i) -> bool:
		return not craft_buildings[hex].is_remote and not craft_buildings[hex].store.is_empty())


func _deliveries_to_data() -> Dictionary:
	var result := {}
	for hex in get_carrier_hexes() + _get_supplied_craft_hexes():
		var place := get_workplace(hex)
		result[hex] = {
			"store": _map_keys(place.store, _get_ingredient_id),
			"load": _map_keys(place.carrier.load, _get_ingredient_id),
			"phase": place.carrier.phase,
			"seconds_left": place.carrier.seconds_left,
			"to_production": place.to_production,
			"to_target": place.carrier.to_target,
		}
	return result


func _load_deliveries(data: Dictionary) -> void:
	for hex: Vector2i in data:
		var place := get_workplace(hex)
		if place == null:
			continue
		for goods: Array in [[place.store, data[hex].store], [place.carrier.load, data[hex].load]]:
			goods[0].merge(_map_keys(goods[1], _find_ingredient))
			goods[0].erase(null)
		place.carrier.phase = data[hex].phase
		place.carrier.seconds_left = data[hex].seconds_left
		place.to_production = data[hex].get("to_production", false)
		place.carrier.to_target = data[hex].get("to_target", false)
	# A carrier on its way to a craft building needs to know which one.
	if get_carrier_hexes().any(func(hex: Vector2i) -> bool:
			return get_workplace(hex).to_production):
		find_ways()


# --- Building upgrades ---

## Upgrades bought for the workplace on a hex. Homes have none.
func get_upgrade_level(hex: Vector2i) -> int:
	var workplace := get_workplace(hex)
	return 0 if workplace == null else workplace.upgrade_level


## How much faster the workers of a building are because of its upgrades.
## How much faster the workers of one building work than at the start: its
## upgrades, discoveries that speed up all work, and a great oak nearby.
func get_upgrade_factor(hex: Vector2i) -> float:
	return (1.0 + get_upgrade_level(hex) * balance.upgrade_bonus_per_level) \
			* (1.0 + get_discovery_effect(DiscoveryDefinition.Effect.WORK_SPEED)) \
			* (1.0 + get_landmark_strength(hex, LandmarkDefinition.Effect.LOCAL_WORK_SPEED)) \
			* (1.0 + _get_knowledge_site_bonus(hex)) * (1.0 + blessing)


func _get_knowledge_site_bonus(hex: Vector2i) -> float:
	if not craft_buildings.has(hex) or craft_buildings[hex].definition != balance.knowledge_source:
		return 0.0
	return get_landmark_strength(hex, LandmarkDefinition.Effect.KNOWLEDGE_SPEED)


## What the next level costs, by ingredient: what the building makes itself.
func get_upgrade_cost(hex: Vector2i) -> Dictionary:
	return _get_upgrade_cost_at(get_upgrade_level(hex), hex)


func can_upgrade(hex: Vector2i) -> bool:
	return plan_upgrades(hex, BuyAmount.levels(1)).levels == 1


## How many levels [param amount] would buy now, and their total cost:
## {"levels": int, "cost": Dictionary by ingredient}.
func plan_upgrades(hex: Vector2i, amount: BuyAmount) -> Dictionary:
	if get_workplace(hex) == null:
		return _NOTHING_TO_BUY.duplicate()
	return _plan_levels(get_upgrade_level(hex), 0, _get_upgrade_cost_at.bind(hex), amount)


## Buys the next level.
func upgrade(hex: Vector2i) -> bool:
	return buy_upgrades(hex, BuyAmount.levels(1)) == 1


## Buys as many levels as [param amount] allows and returns how many. What they
## cost counts towards taking the building down.
func buy_upgrades(hex: Vector2i, amount: BuyAmount) -> int:
	var plan := plan_upgrades(hex, amount)
	if plan.levels == 0:
		return 0
	_pay(hex, plan.cost)
	get_workplace(hex).upgrade_level += plan.levels
	changed.emit()
	return plan.levels


# The level comes first, so the hex can be bound to the end.
func _get_upgrade_cost_at(level: int, hex: Vector2i) -> Dictionary:
	var base: int
	var ingredient: Variant
	if farmsteads.has(hex):
		base = balance.farmstead_upgrade_food
		ingredient = &"food"
	elif lumber_camps.has(hex):
		base = balance.lumber_camp_upgrade_wood
		ingredient = &"wood"
	elif hunting_cabins.has(hex):
		base = balance.cabin_upgrade_food
		ingredient = &"food"
	elif mines.has(hex):
		base = balance.mine_upgrade_pieces
		ingredient = mines[hex].mineral
	elif craft_buildings.has(hex):
		base = balance.craft_upgrade_products
		ingredient = craft_buildings[hex].definition
	else:
		return {}
	return {ingredient: _scaled_cost(base, balance.upgrade_cost_growth, level)}


# Adds up level after level for as long as [param amount] allows. A
# [param last_level] of 0 means there is none.
func _plan_levels(level: int, last_level: int, get_cost_at: Callable,
		amount: BuyAmount) -> Dictionary:
	var total := {}
	var bought := 0
	while bought < MAX_LEVELS_AT_ONCE \
			and (amount.max_levels == 0 or bought < amount.max_levels) \
			and (last_level == 0 or level + bought < last_level):
		var cost: Dictionary = get_cost_at.call(level + bought)
		var fits := cost.keys().all(func(ingredient: Variant) -> bool:
			return total.get(ingredient, 0) + cost[ingredient] \
					<= floori(get_stock(ingredient) * amount.stock_share))
		if not fits:
			break
		for ingredient: Variant in cost:
			total[ingredient] = total.get(ingredient, 0) + cost[ingredient]
		bought += 1
	return {"levels": bought, "cost": total}


# --- Demolition ---

## Why the building or field on a hex can't be taken down.
func get_demolish_problem(hex: Vector2i) -> DemolishProblem:
	if farmland.has(hex):
		return DemolishProblem.LAST_FIELD if farmland.size() == 1 else DemolishProblem.NONE
	if huts.has(hex):
		var housing_left := get_housing() - get_home_housing(huts[hex])
		return DemolishProblem.WORKERS_NEED_ROOM if housing_left < worker_count \
				else DemolishProblem.NONE
	if storehouses.has(hex):
		return DemolishProblem.NONE
	return DemolishProblem.NOTHING_THERE if get_workplace(hex) == null else DemolishProblem.NONE


## What comes back when the building or field on a hex is taken down, by
## ingredient. Nothing for what was built before prices were remembered.
func get_refund(hex: Vector2i) -> Dictionary:
	var result := {}
	var spent: Dictionary = _spent.get(hex, {})
	for ingredient: Variant in spent:
		var amount := floori(spent[ingredient] * balance.refund_share)
		if amount > 0:
			result[ingredient] = amount
	return result


## Takes down the building or field on a hex. Its workers become idle, and
## cleared trees don't come back.
func demolish(hex: Vector2i) -> bool:
	if get_demolish_problem(hex) != DemolishProblem.NONE:
		return false
	var refund := get_refund(hex)
	for ingredient: Variant in refund:
		add_to_stock(ingredient, refund[ingredient])
	_are_ways_old = true
	for things: Dictionary in [farmland, farmsteads, lumber_camps, hunting_cabins, mines, huts,
			craft_buildings, storehouses]:
		things.erase(hex)
	_spent.erase(hex)
	changed.emit()
	return true


# --- Research ---

func get_research_level(research: ResearchDefinition) -> int:
	return _research_levels.get(research, 0)


func get_research_cost(research: ResearchDefinition) -> int:
	return _get_research_cost_at(get_research_level(research), research).values()[0]


## Research become known with the building that makes what they cost.
func is_research_known(research: ResearchDefinition) -> bool:
	return count_craft_buildings(research.paid_with) > 0


## The known research that improve the building on a hex.
func get_research_at(hex: Vector2i) -> Array[ResearchDefinition]:
	return balance.research.filter(func(research: ResearchDefinition) -> bool:
		return is_research_known(research) and _improves(research, hex))


func can_buy_research(research: ResearchDefinition) -> bool:
	return plan_research(research, BuyAmount.levels(1)).levels == 1


func buy_research(research: ResearchDefinition) -> bool:
	return buy_research_levels(research, BuyAmount.levels(1)) == 1


## How many levels [param amount] would buy now, and their total cost:
## {"levels": int, "cost": Dictionary by ingredient}.
func plan_research(research: ResearchDefinition, amount: BuyAmount) -> Dictionary:
	if not balance.research.has(research) or not is_research_known(research):
		return _NOTHING_TO_BUY.duplicate()
	return _plan_levels(get_research_level(research), research.max_level,
			_get_research_cost_at.bind(research), amount)


## Buys as many levels as [param amount] allows and returns how many.
func buy_research_levels(research: ResearchDefinition, amount: BuyAmount) -> int:
	var plan := plan_research(research, amount)
	if plan.levels == 0:
		return 0
	for ingredient: Variant in plan.cost:
		set_stock(ingredient, get_stock(ingredient) - plan.cost[ingredient])
	_research_levels[research] = get_research_level(research) + plan.levels
	changed.emit()
	return plan.levels


func _get_research_cost_at(level: int, research: ResearchDefinition) -> Dictionary:
	return {research.paid_with: _scaled_cost(research.base_cost, research.cost_growth, level)}


func _improves(research: ResearchDefinition, hex: Vector2i) -> bool:
	match research.place:
		ResearchDefinition.Place.FARMSTEADS:
			return farmsteads.has(hex)
		ResearchDefinition.Place.LUMBER_CAMPS:
			return lumber_camps.has(hex)
		ResearchDefinition.Place.MINES:
			return mines.has(hex)
		ResearchDefinition.Place.HOMES:
			return huts.has(hex)
		ResearchDefinition.Place.CARRIERS:
			return get_outposts().has(hex)
		_:
			return craft_buildings.has(hex) and (research.craft_building == null
					or research.craft_building == craft_buildings[hex].definition)


## Seconds for farmland to ripen on its own. Research never touch clicks, so
## production slowly outgrows clicking.
func get_grow_seconds() -> float:
	return balance.grow_seconds / (1.0 + _get_bonus(ResearchDefinition.Effect.GROWTH_SPEED))


## Seconds for a field to ripen on its own, which depends on its climate.
func get_field_grow_seconds(hex: Vector2i) -> float:
	var growth := balance.get_climate_growth(get_climate(hex))
	if get_climate(hex) in [TerrainMap.Climate.HOT, TerrainMap.Climate.SCORCHING]:
		growth *= 1.0 + get_discovery_effect(DiscoveryDefinition.Effect.HOT_GROWTH)
	return get_grow_seconds() / growth


## The band's climate, except that a hot spring makes cold land around it mild.
func get_climate(hex: Vector2i) -> TerrainMap.Climate:
	var climate := _terrain.get_climate(hex)
	if climate in [TerrainMap.Climate.FREEZING, TerrainMap.Climate.COLD] \
			and is_near_landmark(hex, LandmarkDefinition.Effect.WARM_LAND):
		return TerrainMap.Climate.TEMPERATE
	return climate


## How much fuel a home on [param hex] burns compared with a lone home on
## temperate land. Neighbours keep it warm.
func get_heating_factor(hex: Vector2i) -> float:
	var warmth := 0.0
	for neighbor in HexMath.neighbors(hex):
		if neighbor == settlement_hex:
			warmth += balance.camp_warmth
		elif huts.has(neighbor):
			warmth += balance.home_warmth
		elif craft_buildings.has(neighbor):
			warmth += craft_buildings[neighbor].definition.warmth
	var climate_heating := balance.get_climate_heating(get_climate(hex))
	if get_climate(hex) in [TerrainMap.Climate.FREEZING, TerrainMap.Climate.COLD]:
		climate_heating *= maxf(
				1.0 - get_discovery_effect(DiscoveryDefinition.Effect.COLD_HEATING), 0.0)
	return climate_heating * maxf(1.0 - warmth, balance.least_heating_share)


func get_harvest_seconds() -> float:
	return balance.worker_harvest_seconds \
			/ (1.0 + _get_bonus(ResearchDefinition.Effect.HARVEST_SPEED))


func get_chop_seconds() -> float:
	return balance.worker_chop_seconds \
			/ (1.0 + _get_bonus(ResearchDefinition.Effect.CHOP_SPEED))


func get_mining_seconds(mineral: MineralDefinition) -> float:
	return mineral.seconds_per_piece \
			/ (1.0 + _get_bonus(ResearchDefinition.Effect.MINING_SPEED))


## Time one worker needs for one product.
func get_craft_seconds(definition: CraftBuildingDefinition) -> float:
	var bonus := _get_bonus(ResearchDefinition.Effect.CRAFT_SPEED)
	for research in _research_levels:
		if research.effect == ResearchDefinition.Effect.OWN_CRAFT_SPEED \
				and research.craft_building == definition:
			bonus += research.amount_per_level * get_research_level(research)
	return definition.seconds_per_product / (1.0 + bonus)


func get_farmstead_reach() -> int:
	return balance.farmstead_reach \
			+ roundi(_get_bonus(ResearchDefinition.Effect.FARMSTEAD_REACH))


func get_wood_per_chop() -> int:
	return balance.wood_per_chop + roundi(_get_bonus(ResearchDefinition.Effect.WOOD_PER_CHOP))


## Room in a home. Level 0 is a plain hut.
func get_home_housing(level: int) -> int:
	var basic_room := balance.hut_housing if level == 0 else balance.homes[level - 1].housing
	return basic_room + roundi(_get_bonus(ResearchDefinition.Effect.HUT_HOUSING))


# --- Hunting ---

## How many animals a forest holds now.
func get_game(forest: Vector2i) -> float:
	return game.get(forest, float(balance.game_per_forest))


## Forests a cabin on [param cabin_hex] hunts, or would hunt if built there.
func get_hunting_grounds(cabin_hex: Vector2i) -> Array[Vector2i]:
	return HexMath.hexes_in_range(cabin_hex, balance.hunting_reach).filter(
			func(hex: Vector2i) -> bool: return forests.has(hex))


## How many animals per second the forests around a cabin get back, the most it
## can hunt for good. Forests shared with other cabins are shared.
func get_game_growth_per_second(cabin_hex: Vector2i) -> float:
	var growth := 0.0
	for forest in get_hunting_grounds(cabin_hex):
		var sharing := hunting_cabins.keys().filter(func(other: Vector2i) -> bool:
			return HexMath.distance(other, forest) <= balance.hunting_reach).size()
		growth += 1.0 / balance.game_regrow_seconds / maxi(sharing, 1)
	return growth


func get_cabin_cost() -> int:
	return _scaled_cost(balance.cabin_base_cost, balance.cabin_cost_growth, hunting_cabins.size())


## Unlike the first lumber camp, even the first cabin needs wood: it comes later.
func get_cabin_wood_cost() -> int:
	return _scaled_cost(balance.cabin_base_wood_cost, balance.cabin_cost_growth,
			hunting_cabins.size())


## Cabins come with huts, after the first lumber camp.
func are_cabins_unlocked() -> bool:
	return are_huts_unlocked()


func can_afford_cabin() -> bool:
	return are_cabins_unlocked() and food >= get_cabin_cost() and wood >= get_cabin_wood_cost()


## On open ground anywhere, near at least one forest.
func can_place_cabin(hex: Vector2i) -> bool:
	return _is_free(hex) and not forests.has(hex) and not get_hunting_grounds(hex).is_empty()


func get_cabin_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_cabin)


func buy_cabin_at(hex: Vector2i) -> bool:
	if not can_afford_cabin() or not can_place_cabin(hex):
		return false
	_pay_for(hex, get_cabin_cost(), get_cabin_wood_cost(), {})
	hunting_cabins[hex] = GatheringPlace.new()
	reveal_around(hex, balance.outpost_sight)
	_are_ways_old = true
	changed.emit()
	return true


# Hunters go round the forests in reach in turn, like woodcutters.
func _hunt_into(forest: Vector2i, cabin: Vector2i) -> bool:
	if get_game(forest) < 1.0 or not _has_room(cabin):
		return false
	game[forest] = get_game(forest) - 1.0
	_store(cabin, &"food", balance.food_per_animal)
	return true


## Also used for time away.
func regrow_game(delta: float) -> void:
	_regrow_game(delta)


func _regrow_game(delta: float) -> void:
	for forest: Vector2i in game.keys():
		# Game leaves a cleared forest for good.
		if not forests.has(forest):
			game.erase(forest)
			continue
		game[forest] += delta / balance.game_regrow_seconds
		if game[forest] >= balance.game_per_forest:
			game.erase(forest)


# --- Lumber camps ---

func get_lumber_camp_cost() -> int:
	return _scaled_cost(balance.camp_base_cost, balance.camp_cost_growth, lumber_camps.size())


func get_lumber_camp_wood_cost() -> int:
	return _scaled_wood_cost(
			balance.camp_base_wood_cost, balance.camp_cost_growth, lumber_camps.size())


func can_afford_lumber_camp() -> bool:
	return are_lumber_camps_unlocked and food >= get_lumber_camp_cost() \
			and wood >= get_lumber_camp_wood_cost() \
			and _has_products(get_materials(ResearchDefinition.Place.LUMBER_CAMPS))


## Camps stand on open ground anywhere on the map, near at least one forest.
func can_place_lumber_camp(hex: Vector2i) -> bool:
	return _is_free(hex) and not forests.has(hex) and not get_forests_in_camp_reach(hex).is_empty()


func get_lumber_camp_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_lumber_camp)


## Forests a camp on [param camp_hex] works, or would work if built there.
func get_forests_in_camp_reach(camp_hex: Vector2i) -> Array[Vector2i]:
	return HexMath.hexes_in_range(camp_hex, balance.camp_reach).filter(
			func(hex: Vector2i) -> bool: return forests.has(hex))


func buy_lumber_camp_at(hex: Vector2i) -> bool:
	if not can_afford_lumber_camp() or not can_place_lumber_camp(hex):
		return false
	_pay_for(hex, get_lumber_camp_cost(), get_lumber_camp_wood_cost(),
			get_materials(ResearchDefinition.Place.LUMBER_CAMPS))
	lumber_camps[hex] = GatheringPlace.new()
	reveal_around(hex, balance.outpost_sight)
	_are_ways_old = true
	changed.emit()
	return true


# --- Shared rules ---

func _grow_by_click(growth: float, clicks_to_grow: int) -> float:
	var result := growth + 1.0 / clicks_to_grow
	return 1.0 if result >= DONE else result


func _harvest(hex: Vector2i, by_worker: bool) -> bool:
	if not is_ripe(hex):
		return false
	farmland[hex] = 0.0
	add_to_stock(&"food", get_food_per_harvest(hex))
	harvested.emit(hex, by_worker)
	changed.emit()
	return true


# A farm worker harvests into the farmstead's store, if there is room.
func _harvest_into(field: Vector2i, farmstead: Vector2i) -> bool:
	if not is_ripe(field) or not _has_room(farmstead):
		return false
	farmland[field] = 0.0
	_store(farmstead, &"food", get_food_per_harvest(field))
	harvested.emit(field, true)
	return true


func _chop_into(tree: Vector2i, camp: Vector2i) -> bool:
	if forests[tree] < 1.0 or not _has_room(camp):
		return false
	forests[tree] = 0.0
	_store(camp, &"wood", get_wood_per_chop())
	chopped.emit(tree)
	return true


func _chop(hex: Vector2i) -> bool:
	if forests[hex] < 1.0:
		return false
	forests[hex] = 0.0
	add_to_stock(&"wood", get_wood_per_chop())
	chopped.emit(hex)
	changed.emit()
	return true


func _advance_mine(hex: Vector2i, delta: float) -> void:
	var mine := mines[hex]
	if not _has_room(hex):
		return
	mine.progress += mine.worker_count * delta * get_upgrade_factor(hex) \
			/ get_mining_seconds(mine.mineral)
	while mine.progress >= DONE:
		mine.progress = maxf(mine.progress - 1.0, 0.0)
		_store(hex, mine.mineral, 1)
		mine.second_progress += get_second_mineral_share(hex)
		while mine.second_progress >= DONE:
			mine.second_progress = maxf(mine.second_progress - 1.0, 0.0)
			_store(hex, mine.second_mineral, 1)
		produced.emit(hex)
		if not _has_room(hex):
			mine.progress = minf(mine.progress, DONE * 0.999)
			return


# Buildings take turns when an ingredient is scarce. The one waiting longest
# comes first, and what it is short of is kept for it. Otherwise buildings that
# need little at a time would always take it before the others have enough.
# Homes come before all of them.
func _tick_craft_buildings(delta: float) -> void:
	var reserved := get_home_reserve()
	for hex: Vector2i in craft_buildings.keys():
		var building := craft_buildings[hex]
		if building.worker_count == 0:
			continue
		var ingredients := get_ingredients(building.definition)
		var missing := ingredients.keys().filter(func(ingredient: Variant) -> bool:
			return _get_available(hex, ingredient, reserved) < ingredients[ingredient])
		if missing.is_empty():
			_advance_craft(hex, building.worker_count * delta * get_upgrade_factor(hex)
					/ get_craft_seconds(building.definition))
		# Out of town a building only uses its own store, so it keeps nothing back.
		if building.is_remote:
			continue
		for ingredient: Variant in missing:
			reserved[ingredient] = reserved.get(ingredient, 0) + ingredients[ingredient]


## Amounts by ingredient: &"food", &"wood" or a [MineralDefinition].
func get_ingredients(definition: CraftBuildingDefinition) -> Dictionary:
	var result := {}
	if definition.food_per_product > 0:
		result[&"food"] = definition.food_per_product
	if definition.wood_per_product > 0:
		result[&"wood"] = definition.wood_per_product
	result.merge(definition.minerals_per_product)
	return result


# Work only moves forward while the ingredients for the next product are there.
func _advance_craft(hex: Vector2i, amount: float) -> void:
	if amount <= 0.0 or not can_craft(hex):
		return
	var building := craft_buildings[hex]
	building.progress += amount
	while building.progress >= DONE and can_craft(hex):
		building.progress = maxf(building.progress - 1.0, 0.0)
		_craft(hex, building.definition)


# Uses what was brought to the building first, then the camp's stock.
func _craft(hex: Vector2i, definition: CraftBuildingDefinition) -> void:
	var building := craft_buildings[hex]
	var ingredients := get_ingredients(definition)
	for ingredient: Variant in ingredients:
		var from_store := mini(building.store.get(ingredient, 0), ingredients[ingredient])
		if from_store > 0:
			building.store[ingredient] -= from_store
			if building.store[ingredient] == 0:
				building.store.erase(ingredient)
		set_stock(ingredient, get_stock(ingredient) - (ingredients[ingredient] - from_store))
	if building.is_remote:
		building.store[definition] = building.store.get(definition, 0) \
				+ get_products_per_batch(hex)
	else:
		add_to_stock(definition, get_products_per_batch(hex))
	# Back to the end of the line.
	craft_buildings.erase(hex)
	craft_buildings[hex] = building
	produced.emit(hex)
	changed.emit()


func _get_craft_hexes_by_workers(definition: CraftBuildingDefinition) -> Array[Vector2i]:
	var hexes: Array[Vector2i] = craft_buildings.keys().filter(
			func(hex: Vector2i) -> bool: return craft_buildings[hex].definition == definition)
	hexes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return craft_buildings[a].worker_count < craft_buildings[b].worker_count)
	return hexes


func _get_bonus(effect: ResearchDefinition.Effect) -> float:
	var bonus := 0.0
	for research in _research_levels:
		if research.effect == effect:
			bonus += research.amount_per_level * _research_levels[research]
	return bonus


func _clear_forest(hex: Vector2i) -> void:
	if forests.has(hex):
		add_to_stock(&"wood", floori(balance.wood_from_clearing * forests[hex]))
		forests.erase(hex)


# get_targets returns the hexes in reach, and gather collects one of them if it
# is ready. Workers with nothing to gather stay ready instead of skipping turns.
func _tick_workers(workplace: GatheringPlace, delta: float, seconds_per_job: float,
		get_targets: Callable, gather: Callable, targets_per_job := 1) -> void:
	for i in workplace.cooldowns.size():
		workplace.cooldowns[i] -= delta
		if workplace.cooldowns[i] > 0.0:
			continue
		var gathered := 0
		while gathered < targets_per_job and _gather_next(workplace, get_targets.call(), gather):
			gathered += 1
		if gathered > 0:
			workplace.cooldowns[i] += seconds_per_job
		else:
			workplace.cooldowns[i] = 0.0


func _gather_next(workplace: GatheringPlace, hexes: Array[Vector2i], gather: Callable) -> bool:
	for step in hexes.size():
		var index := (workplace.next_target + step) % hexes.size()
		if gather.call(hexes[index]):
			workplace.next_target = (index + 1) % hexes.size()
			return true
	return false


## Also false for landmarks, and for forests a grove keeps from being cleared.
func _is_free(hex: Vector2i) -> bool:
	return revealed.has(hex) and _terrain.soil.has(hex) \
			and hex != settlement_hex and not farmland.has(hex) \
			and not farmsteads.has(hex) and not lumber_camps.has(hex) and not huts.has(hex) \
			and not hunting_cabins.has(hex) and not craft_buildings.has(hex) and not ruins.has(hex) and not storehouses.has(hex) \
			and not landmarks.has(hex) and not is_protected_forest(hex) \
			and not is_ice(hex)


## Part of a frozen lake's ice.
func is_ice(hex: Vector2i) -> bool:
	return transport.lasting_roads.has(hex) \
			and is_near_landmark(hex, LandmarkDefinition.Effect.FROZEN_LAKE)


## A forest in reach of an ancient grove, which can be chopped but not cleared.
func is_protected_forest(hex: Vector2i) -> bool:
	return forests.has(hex) and is_near_landmark(hex, LandmarkDefinition.Effect.FAST_FORESTS)


func _is_in_reach_of(sources: Array[Vector2i], hex: Vector2i, reach: int) -> bool:
	for source in sources:
		if HexMath.distance(source, hex) <= reach:
			return true
	return false


## What the next building of a kind needs besides food and wood.
func get_materials(place: ResearchDefinition.Place, craft_building: CraftBuildingDefinition = null
		) -> Dictionary[CraftBuildingDefinition, int]:
	var owned := _count_place(place, craft_building)
	var result: Dictionary[CraftBuildingDefinition, int] = {}
	for material in balance.building_materials:
		if material.place != place or (material.craft_building != null
				and material.craft_building != craft_building):
			continue
		var amount := material.get_amount(owned)
		if amount > 0:
			result[material.made_by] = result.get(material.made_by, 0) + amount
	return result


func _count_place(place: ResearchDefinition.Place, craft_building: CraftBuildingDefinition) -> int:
	match place:
		ResearchDefinition.Place.FARMSTEADS:
			return farmsteads.size()
		ResearchDefinition.Place.LUMBER_CAMPS:
			return lumber_camps.size()
		ResearchDefinition.Place.MINES:
			return mines.size()
		ResearchDefinition.Place.HOMES:
			return huts.size()
		_:
			return count_craft_buildings(craft_building)


func _has_products(amounts: Dictionary[CraftBuildingDefinition, int]) -> bool:
	return amounts.keys().all(func(definition: CraftBuildingDefinition) -> bool:
		return get_product_count(definition) >= amounts[definition])


func _spend_products(amounts: Dictionary[CraftBuildingDefinition, int]) -> void:
	for definition in amounts:
		_products[definition] = get_product_count(definition) - amounts[definition]


## Takes the price of something built on [param hex] and remembers it there.
func _pay_for(hex: Vector2i, food_cost: int, wood_cost: int,
		products: Dictionary[CraftBuildingDefinition, int]) -> void:
	var price: Dictionary = {&"food": food_cost, &"wood": wood_cost}
	price.merge(products)
	_pay(hex, price)


## Takes a price by ingredient and remembers it on [param hex].
## Clay banks nearby make it cheaper.
func _pay(hex: Vector2i, price: Dictionary) -> void:
	_settle_climate(hex)
	var spent: Dictionary = _spent.get_or_add(hex, {})
	var share := 1.0 - get_build_discount(hex)
	for ingredient: Variant in price:
		var amount := roundi(price[ingredient] * share)
		set_stock(ingredient, get_stock(ingredient) - amount)
		spent[ingredient] = spent.get(ingredient, 0) + amount


## The share less that building on [param hex] costs.
func get_build_discount(hex: Vector2i) -> float:
	return clampf(get_landmark_strength(hex, LandmarkDefinition.Effect.BUILD_DISCOUNT), 0.0, 1.0)


func _scaled_cost(base: int, growth: float, owned: float) -> int:
	return ceili(minf(base * pow(growth, owned), MAX_COST))


## The first farmstead and lumber camp cost no wood. Nothing produces wood until
## the first lumber camp stands, so charging for it could leave the player stuck.
func _scaled_wood_cost(base: int, growth: float, owned: int) -> int:
	return 0 if owned == 0 else _get_wood_price(_scaled_cost(base, growth, owned - 1))


func _get_wood_price(full_price: int) -> int:
	return ceili(full_price / (1.0 + _get_bonus(ResearchDefinition.Effect.BUILDING_WOOD)))


## A building that workers can be assigned to.
## Walks goods from one building to the camp and back.
class Carrier:
	enum Phase { HOME, GOING, RETURNING }
	var phase := Phase.HOME
	## Until the end of the current leg.
	var seconds_left := 0.0
	var load := {}
	## This trip goes to the craft building the outpost supplies, not the camp.
	var to_target := false


class Workplace:
	## By ingredient. At outposts goods waiting for the carrier; at craft buildings
	## goods brought to them and, out of town, products waiting for the carrier.
	var store := {}
	var carrier := Carrier.new()
	## The way to the camp, empty if there is none.
	var way: Array[Vector2i] = []
	var trip_seconds := INF
	## Outposts only: send to the nearest craft building that uses the goods.
	var to_production := false
	## The craft building it sends to and the way there, found by find_ways.
	var target := NO_TARGET
	var target_way: Array[Vector2i] = []
	var target_trip_seconds := INF

	var worker_count := 0
	## The tier: 0 is the plain building, 1 the first better version of its kind.
	var level := 0
	## Bought upgrades. Has no last level.
	var upgrade_level := 0


## Its workers each walk to something in reach, gather it and come back.
class GatheringPlace extends Workplace:
	## Seconds until each worker can gather again.
	var cooldowns: Array[float] = []
	## Where workers resume looking, so everything in reach gets a turn.
	var next_target := 0


class Mine extends Workplace:
	var mineral: MineralDefinition
	## How much of the next piece is dug up, from 0.0 to 1.0.
	var progress := 0.0
	## Found when the mine gets deeper, null until then.
	var second_mineral: MineralDefinition
	var second_progress := 0.0

	func _init(mined_mineral: MineralDefinition) -> void:
		mineral = mined_mineral


class CraftBuilding extends Workplace:
	var definition: CraftBuildingDefinition
	## Built out of town, so it has a carrier and only uses what it holds.
	var is_remote := false
	## How much of the next product is done, from 0.0 to 1.0.
	var progress := 0.0

	func _init(building_definition: CraftBuildingDefinition) -> void:
		definition = building_definition
