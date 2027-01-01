class_name World extends RefCounted
## Everything settlements share: discoveries, research, great projects, travellers
## and the sky, and the map of the world. Creates the settlements and runs them. Each
## has its own land.

## Where the first settlement is on the map of the world.
const HOME := Vector2i.ZERO
## Settlements live on what others and outposts send. So time away passes for all of
## them in pieces of about this length, but not in more pieces than that.
const AWAY_PIECE_SECONDS := 1800.0
## Outposts only send, so longer pieces are enough for them.
const AWAY_PIECE_SECONDS_WITH_OUTPOSTS := 7200.0
const MAX_AWAY_PIECES := 24

var catalog: Catalog
## What research, discoveries and projects give everywhere.
var bonuses: Bonuses
var discoveries: Discoveries
var research: Research
var visits: TravellerVisits
var sky: SkyWatch
var projects: Projects
## All regions, settled or not.
var map: WorldMap
var scouting: Scouting
var expeditions: Expeditions
var wagons: Wagons
var trade: TradeRoutes
var road_trade: RoadTrade
var megaprojects: Megaprojects
var union := WorldUnion.new()
var callings: Callings
var outposts: Outposts
var explorers: Explorers
var delves: Delves
var treasures := Treasures.new()
## Those that have been brought home.
var relics: Array[PlaceDef] = []
var settlements: Array[Settlement] = []
var work_manager: WorkManager
## The one the player looks at. It pays for shared things and meets travellers.
var current: Settlement

## For what isn't tied to any land.
var modifiers: Modifiers


func _init(all_data: Catalog, world_map: WorldMap) -> void:
	catalog = all_data
	map = world_map
	bonuses = Bonuses.new()
	bonuses.set_source(Bonuses.Source.LAND, &"land", catalog.rules.land_modifiers)
	modifiers = Modifiers.new(bonuses)
	discoveries = Discoveries.new(catalog.discoveries.values(), bonuses, modifiers, _has_place)
	research = Research.new(catalog.research.values(), bonuses, discoveries)
	visits = TravellerVisits.new(self)
	sky = SkyWatch.new(catalog, bonuses, modifiers)
	projects = Projects.new(bonuses, discoveries, catalog)
	work_manager = WorkManager.new(catalog.rules.workers)
	scouting = Scouting.new(map, catalog.rules.world, discoveries, projects)
	wagons = Wagons.new(catalog.rules.trade, modifiers)
	expeditions = Expeditions.new(map, catalog.rules.world, discoveries, scouting,
			wagons)
	callings = Callings.new(map, catalog.rules.world, discoveries, catalog.callings.values())
	var ways := WagonWays.new(map, catalog.rules.trade, scouting, modifiers)
	trade = TradeRoutes.new(map, catalog.rules.trade, discoveries, wagons, callings, ways)
	road_trade = RoadTrade.new(map, trade, catalog.get_wares())
	megaprojects = Megaprojects.new(map, catalog.rules.trade, trade, wagons, ways, scouting,
			bonuses, callings, catalog.megaprojects.values())
	outposts = Outposts.new(map, catalog.rules.outposts, discoveries, scouting, modifiers,
			callings, catalog.outposts.values())
	explorers = Explorers.new(map, catalog.rules.explorers, catalog.rules.world, discoveries,
			scouting, outposts, bonuses, modifiers, [catalog.get_weapons(), catalog.get_armour()])
	delves = Delves.new(map, explorers, scouting, modifiers, catalog)


## [param world_seed] decides what lies beyond the first settlement.
static func start_new(terrain: TerrainMap, layout: StartingLayout, all_data: Catalog,
		world_seed: int) -> World:
	var world := World.new(all_data, WorldMap.generate(world_seed, all_data))
	world.found_settlement(HOME, terrain, layout)
	return world


## Starts a settlement on land of its own.
func found_settlement(region: Vector2i, terrain: TerrainMap,
		layout: StartingLayout) -> Settlement:
	var settlement := _add_settlement(region, terrain, layout)
	settlement.begin(catalog.rules.exploration)
	return settlement


## Starts one with settlers from another region, on the land that belongs there. What
## it is for may be null.
func settle(region: Vector2i, from: Vector2i, calling: CallingDef = null) -> Settlement:
	map.name_region(region)
	var land := RegionLand.make(map.get_region(region), catalog)
	var settlement := found_settlement(region, land.terrain, land.layout)
	settlement.settle_in(get_settlement(from), discoveries)
	_uncover_wonder(settlement)
	var rules := catalog.rules.world
	var first := rules.first_buildings.duplicate()
	if calling != null and callings.take_up(calling, settlement):
		first.append_array(calling.first_buildings)
	Settlers.new(settlement, discoveries).put_up(first, rules.first_fields)
	return settlement


## What people call a settlement: like its region.
func get_settlement_name(settlement: Settlement) -> String:
	var region := map.get_region(settlement.region)
	return catalog.rules.world.home_name if region == null else region.get_title()


## The settlement in a region, or null.
func get_settlement(region: Vector2i) -> Settlement:
	for settlement in settlements:
		if settlement.region == region:
			return settlement
	return null


## Call with a fixed timestep.
func tick(delta: float) -> void:
	visits.tick(self, delta)
	sky.tick(self, delta)
	scouting.tick(self, delta)
	expeditions.tick(self, delta)
	trade.tick(self, delta)
	road_trade.tick(self, delta)
	megaprojects.tick(self, delta)
	union.update(self)
	outposts.tick(self, delta)
	explorers.tick(self, delta)
	delves.tick(self, delta)
	treasures.check_buildings(self)
	for settlement in settlements:
		settlement.tick(delta)
	work_manager.tick(self, delta)
	callings.send_knowledge(self)


## Makes up for time the game was closed.
func pass_time(seconds: float) -> void:
	if seconds <= 0.0:
		return
	visits.pass_time(self, seconds)
	sky.pass_time()
	var pieces := clampi(ceili(seconds / _get_away_piece_seconds()), 1, MAX_AWAY_PIECES)
	for i in pieces:
		for settlement in settlements:
			var stocks := settlement.trends.get_steady_stocks()
			TimeAway.apply(settlement, seconds / pieces, pieces)
			work_manager.manage_after(self, settlement, stocks, seconds / pieces)
		callings.send_knowledge(self)
		scouting.tick(self, seconds / pieces)
		expeditions.tick(self, seconds / pieces)
		trade.tick(self, seconds / pieces)
		road_trade.tick(self, seconds / pieces)
		megaprojects.tick(self, seconds / pieces)
		union.update(self)
		outposts.tick(self, seconds / pieces)
		explorers.tick(self, seconds / pieces)
		delves.tick(self, seconds / pieces)


func to_save_data() -> Dictionary:
	return {
		"discoveries": discoveries.to_save_data(),
		"research": research.to_save_data(),
		"travellers": visits.to_save_data(),
		"sky": sky.to_save_data(),
		"projects": projects.to_save_data(),
		"world_map": map.to_save_data(),
		"scouting": scouting.to_save_data(),
		"expeditions": expeditions.to_save_data(),
		"wagons": wagons.to_save_data(),
		"trade": trade.to_save_data(),
		"road_trade": road_trade.to_save_data(),
		"megaprojects": megaprojects.to_save_data(),
		"callings": callings.to_save_data(),
		"outposts": outposts.to_save_data(),
		"explorers": explorers.to_save_data(),
		"delves": delves.to_save_data(),
		"treasures": treasures.to_save_data(),
		"relics": relics.map(func(relic: PlaceDef) -> String: return String(relic.id)),
		"current": current.region,
		"settlements": settlements.map(func(settlement: Settlement) -> Dictionary:
			return settlement.to_save_data()),
	}


static func from_save_data(data: Dictionary, all_data: Catalog) -> World:
	# Saves from before there was a world outside get a new one.
	var world_map := WorldMap.from_save_data(data.world_map, all_data) \
			if data.has("world_map") else WorldMap.generate(randi(), all_data)
	var world := World.new(all_data, world_map)
	world.discoveries.load_save_data(data.discoveries, all_data)
	world.research.load_save_data(data.research, all_data)
	world.visits.load_save_data(data.travellers, all_data)
	world.sky.load_save_data(data.get("sky", {}))
	world.projects.load_save_data(data.get("projects", {}), all_data)
	world.scouting.load_save_data(data.get("scouting", {}))
	world.expeditions.load_save_data(data.get("expeditions", {}), all_data)
	world.wagons.load_save_data(data.get("wagons", {}))
	world.trade.load_save_data(data.get("trade", {}), all_data)
	world.road_trade.load_save_data(data.get("road_trade", {}))
	world.megaprojects.load_save_data(data.get("megaprojects", {}), all_data)
	world.outposts.load_save_data(data.get("outposts", {}), all_data)
	world.explorers.load_save_data(data.get("explorers", {}), all_data)
	world.delves.load_save_data(data.get("delves", {}))
	for id: String in data.get("relics", []):
		if all_data.places.has(StringName(id)):
			world.relics.append(all_data.places[StringName(id)])
	world.explorers.give_all(world.relics)
	for saved in _get_saved_settlements(data):
		world._add_settlement(saved.region, TerrainMap.from_save_data(saved.terrain),
				StartingLayout.from_save_data(saved.layout, all_data)) \
				.load_save_data(saved, all_data)
	world.callings.load_save_data(data.get("callings", {}), world.settlements, all_data)
	world.union.update(world)
	world.treasures.load_save_data(data.get("treasures", {}), world)
	var looked_at := world.get_settlement(data.get("current", HOME))
	if looked_at != null:
		world.current = looked_at
	return world


# Before settlements had land of their own, it was saved with the world.
static func _get_saved_settlements(data: Dictionary) -> Array[Dictionary]:
	var saved: Array[Dictionary] = []
	for settlement: Dictionary in data.settlements:
		if not settlement.has("terrain"):
			settlement = settlement.merged({"region": HOME, "terrain": data.terrain,
					"layout": data.layout, "map": data.map, "exploration": data.exploration})
		saved.append(settlement)
	return saved


func _add_settlement(region: Vector2i, terrain: TerrainMap,
		layout: StartingLayout) -> Settlement:
	var place := map.get_region(region)
	var settlement := Settlement.new(region, terrain, layout, bonuses, discoveries, projects,
			catalog, null if place == null else place.speciality)
	settlement.storage.supplies = megaprojects.get_line(region)
	settlements.append(settlement)
	projects.count_settlements(settlements.size())
	if current == null:
		current = settlement
	return settlement


# Settlers know where it lies, and leave room for it.
func _uncover_wonder(settlement: Settlement) -> void:
	var region := map.get_region(settlement.region)
	if region.wonder == null:
		return
	var hex := WonderGround.new(settlement.map, settlement.buildings.center) \
			.find(region.wonder, region.map_seed)
	if hex != RegionMap.NOWHERE:
		projects.add_ruin(region.wonder, hex, settlement)
		settlement.sight.look_from_ruin(region.wonder.get_hexes(hex))


# INF while nobody depends on anybody else, nor changes their work.
func _get_away_piece_seconds() -> float:
	if trade.is_running() or megaprojects.is_running() or road_trade.is_possible(self) \
			or expeditions.journey != null or callings.is_sending_knowledge() \
			or settlements.any(func(settlement: Settlement) -> bool:
				return work_manager.is_managing(self, settlement)):
		return AWAY_PIECE_SECONDS
	return INF if outposts.all.is_empty() else AWAY_PIECE_SECONDS_WITH_OUTPOSTS


func _has_place(discovery: DiscoveryDef) -> bool:
	if discovery.needs_project != null and not projects.has_stages(
			discovery.needs_project, discovery.needs_stages):
		return false
	return settlements.any(func(settlement: Settlement) -> bool:
		return DiscoveryPlaces.has_place(discovery, settlement))
