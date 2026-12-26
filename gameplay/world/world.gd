class_name World extends RefCounted
## Everything settlements share: the map, bonuses, discoveries, research and
## travellers. Creates the settlements and runs them.

## Only for news; the view asks for everything else.
signal landmark_found(hex: Vector2i)

var catalog: Catalog
var map: WorldMap
var modifiers: Modifiers
var discoveries: Discoveries
var research: Research
var exploration: Exploration
var visits: TravellerVisits
var sky: SkyWatch
var projects: Projects
var settlements: Array[Settlement] = []
## The one the player looks at. It pays for shared things and meets travellers.
var current: Settlement

var _layout: StartingLayout


func _init(terrain: TerrainMap, layout: StartingLayout, all_data: Catalog) -> void:
	catalog = all_data
	_layout = layout
	map = WorldMap.new(terrain, layout)
	map.landmark_found.connect(_on_landmark_found)
	modifiers = Modifiers.new(map)
	modifiers.set_source(Modifiers.Source.LAND, &"land", catalog.rules.land_modifiers)
	discoveries = Discoveries.new(catalog.discoveries.values(), modifiers, _has_place)
	research = Research.new(catalog.research.values(), modifiers, discoveries)
	exploration = Exploration.new(map, catalog.rules.exploration, discoveries)
	visits = TravellerVisits.new(self)
	sky = SkyWatch.new(catalog, modifiers)
	projects = Projects.new(map, modifiers, discoveries, catalog)


static func start_new(terrain: TerrainMap, layout: StartingLayout, all_data: Catalog) -> World:
	var world := World.new(terrain, layout, all_data)
	var settlement := world._add_settlement(layout.settlement_hex)
	var rules := all_data.rules.exploration
	settlement.land.plant(rules.starting_tile, layout.field_hex)
	world.map.reveal_around(layout.field_hex, rules.tile_sight)
	return world


## Call with a fixed timestep.
func tick(delta: float) -> void:
	map.tick(delta)
	visits.tick(self, delta)
	sky.tick(self, delta)
	for settlement in settlements:
		settlement.tick(delta)


## Makes up for time the game was closed.
func pass_time(seconds: float) -> void:
	if seconds <= 0.0:
		return
	visits.pass_time(self, seconds)
	sky.pass_time()
	for settlement in settlements:
		TimeAway.apply(settlement, seconds)
	map.tick(seconds)


func to_save_data() -> Dictionary:
	return {
		"terrain": map.terrain.to_save_data(),
		"layout": _layout.to_save_data(),
		"map": map.to_save_data(),
		"discoveries": discoveries.to_save_data(),
		"research": research.to_save_data(),
		"exploration": exploration.to_save_data(),
		"travellers": visits.to_save_data(),
		"sky": sky.to_save_data(),
		"projects": projects.to_save_data(),
		"settlements": settlements.map(func(settlement: Settlement) -> Dictionary:
			return settlement.to_save_data()),
	}


static func from_save_data(data: Dictionary, all_data: Catalog) -> World:
	var layout := StartingLayout.from_save_data(data.layout, all_data)
	var world := World.new(TerrainMap.from_save_data(data.terrain), layout, all_data)
	# Before the settlements, so nothing they see counts as found again.
	world.map.load_save_data(data.map)
	world.discoveries.load_save_data(data.discoveries, all_data)
	world.research.load_save_data(data.research, all_data)
	world.exploration.load_save_data(data.exploration)
	world.visits.load_save_data(data.travellers, all_data)
	world.sky.load_save_data(data.get("sky", {}))
	world.projects.load_save_data(data.get("projects", {}), all_data)
	for saved: Dictionary in data.settlements:
		world._add_settlement(saved.camp).load_save_data(saved, all_data)
	return world


func _add_settlement(camp_hex: Vector2i) -> Settlement:
	var settlement := Settlement.new(
			camp_hex, map, modifiers, discoveries, projects, catalog)
	settlements.append(settlement)
	if current == null:
		current = settlement
	return settlement


func _on_landmark_found(hex: Vector2i) -> void:
	var landmark := map.landmarks[hex]
	if current != null:
		current.storage.store_all(exploration.get_landmark_reward(landmark))
	if landmark.effect == LandmarkDef.Effect.LOOKOUT:
		map.reveal_around(hex, landmark.reach)
	landmark_found.emit(hex)


func _has_place(discovery: DiscoveryDef) -> bool:
	return settlements.any(func(settlement: Settlement) -> bool:
		return DiscoveryPlaces.has_place(discovery, settlement, map))
