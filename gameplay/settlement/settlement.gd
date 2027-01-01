class_name Settlement extends RefCounted
## One settlement. Creates its systems, runs them in the right order and saves
## them. Holds no rules of its own: each is in the file of the system it belongs to.
##
## Systems get the parts they need, never the settlement itself. That keeps them
## testable on their own, and keeps this file small.

## Something worth telling came into sight.
signal landmark_found(landmark: LandmarkDef)

## Which one it is: its place on the map of the world.
var region: Vector2i
var map: RegionMap
## What all bonuses come to on this land.
var modifiers: Modifiers
var exploration: Exploration
var buildings: Buildings
var storage: CampStorage
var land: Land
var workforce: Workforce
var work_orders: WorkOrders
var trends: StockTrends
var history: StockHistory
var heating: Heating
var land_works: LandWorks
var sight: Sight
var upkeep: Upkeep
var reserves: Reserves
var work_speed: WorkSpeed
var stores: Stores
var side_finds: SideFinds
var gathering: Gathering
var mining: Mining
var production: Production
var steady_income: SteadyIncome
var goods: BuildingGoods
var roads: Roads
var ways: Ways
var carriers: Carriers
var construction: Construction
var upgrades: BuildingUpgrades

var _layout: StartingLayout


func _init(in_region: Vector2i, terrain: TerrainMap, layout: StartingLayout, bonuses: Bonuses,
		discoveries: Discoveries, projects: Projects, catalog: Catalog,
		speciality: SpecialityDef = null) -> void:
	var rules := catalog.rules
	region = in_region
	_layout = layout
	map = RegionMap.new(terrain, layout)
	map.landmark_found.connect(_on_landmark_found)
	modifiers = Modifiers.new(bonuses, map, speciality)
	bonuses.changed.connect(_change_land)
	_change_land()
	exploration = Exploration.new(map, rules.exploration, discoveries)
	buildings = Buildings.new(layout.settlement_hex)
	buildings.build(rules.camp, layout.settlement_hex)
	storage = CampStorage.new(buildings, map, projects, modifiers, region, rules.storage)
	land = Land.new(catalog.tiles.values(), map, buildings, modifiers)
	workforce = Workforce.new(buildings, storage, modifiers, rules.workers)
	trends = StockTrends.new(storage, workforce)
	history = StockHistory.new(storage)
	heating = Heating.new(map, buildings, modifiers, rules.homes)
	upkeep = Upkeep.new(buildings, storage, workforce, heating, modifiers, catalog)
	reserves = Reserves.new(storage, upkeep)
	land_works = LandWorks.new(map, buildings, upkeep, projects, region)
	work_speed = WorkSpeed.new(upkeep, modifiers, rules.buildings)
	stores = Stores.new(buildings, modifiers, rules.transport)
	side_finds = SideFinds.new(buildings, storage, modifiers, catalog.get_deposits())
	gathering = Gathering.new(buildings, land, stores, work_speed, side_finds)
	mining = Mining.new(map, buildings, stores, work_speed, side_finds, catalog.get_deposits())
	production = Production.new(
			buildings, storage, stores, reserves, work_speed, modifiers, discoveries)
	steady_income = SteadyIncome.new(buildings, storage, workforce, modifiers,
			rules.travellers.knowledge)
	goods = BuildingGoods.new(gathering, mining, production)
	work_orders = WorkOrders.new(buildings, goods, catalog.buildings.values())
	roads = Roads.new(map.lasting_roads, rules.transport)
	ways = Ways.new(map, buildings, land, roads, modifiers, goods, rules.transport)
	production.work_list_changed.connect(ways.forget)
	carriers = Carriers.new(buildings, storage, stores, ways, roads, production, reserves)
	sight = Sight.new(map, buildings, modifiers, projects, region, rules.exploration)
	construction = Construction.new(map, buildings, land, storage, workforce, discoveries,
			projects, modifiers, sight, rules)
	upgrades = BuildingUpgrades.new(buildings, construction.prices, storage,
			construction.spending, goods, modifiers, rules.buildings)


## Puts down what a new settlement begins with. A loaded one has it already.
func begin(rules: ExplorationRules) -> void:
	sight.look_from_all()
	if _layout.field_hex != RegionMap.NOWHERE:
		land.plant(rules.starting_tile, _layout.field_hex)
		sight.look_from_tile(_layout.field_hex)


## For settlers from [param home]: they know every resource it knows and put up the
## best camp there is right away.
func settle_in(home: Settlement, discoveries: Discoveries) -> void:
	storage.known = home.storage.known.duplicate()
	var camp := buildings.get_at(buildings.center).definition
	while camp.tier_upgrade != null and discoveries.allow(camp.tier_upgrade):
		camp = camp.tier_upgrade
	buildings.rebuild(buildings.center, camp)


## Call with a fixed timestep. Upkeep comes before production, so homes take what
## they need before anything is crafted.
func tick(delta: float) -> void:
	map.tick(delta)
	roads.tick(delta)
	land.tick(delta)
	upkeep.tick(delta)
	land_works.tick(delta)
	gathering.tick(delta)
	mining.tick(delta)
	carriers.tick(delta)
	production.tick(delta)
	steady_income.tick(delta)
	trends.tick(delta)
	history.tick(delta)


## One click on a hex: grows a field or forest, or works in a building.
func click(hex: Vector2i) -> bool:
	var tile := land.get_clickable(hex)
	if tile != null:
		storage.store_all(land.click(tile, hex))
		return true
	var building := buildings.get_at(hex)
	return building != null and building.definition.production != null \
			and production.click(building)


func to_save_data() -> Dictionary:
	return {
		"region": region,
		"terrain": map.terrain.to_save_data(),
		"layout": _layout.to_save_data(),
		"map": map.to_save_data(),
		"exploration": exploration.to_save_data(),
		"buildings": buildings.to_save_data(),
		"storage": storage.to_save_data(),
		"land": land.to_save_data(),
		"workforce": workforce.to_save_data(),
		"work_orders": work_orders.to_save_data(),
		"trends": trends.to_save_data(),
		"history": history.to_save_data(),
		"upkeep": upkeep.to_save_data(),
		"reserves": reserves.to_save_data(),
		"land_works": land_works.to_save_data(),
		"stores": stores.to_save_data(),
		"gathering": gathering.to_save_data(),
		"side_finds": side_finds.to_save_data(),
		"mining": mining.to_save_data(),
		"production": production.to_save_data(),
		"roads": roads.to_save_data(),
		"ways": ways.to_save_data(),
		"carriers": carriers.to_save_data(),
		"construction": construction.to_save_data(),
		"upgrades": upgrades.to_save_data(),
	}


## The terrain and the layout went in when it was created. The map comes first, so
## nothing in sight counts as found again, then buildings, because the others look
## things up there.
func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	OldSaves.join_buildings(data, catalog)
	map.load_save_data(data.map)
	exploration.load_save_data(data.exploration)
	buildings.load_save_data(data.buildings, catalog)
	storage.load_save_data(data.storage)
	land.load_save_data(data.land)
	workforce.load_save_data(data.workforce)
	trends.load_save_data(data.get("trends", {}))
	upkeep.load_save_data(data.upkeep, catalog)
	# Older saves have none of these.
	history.load_save_data(data.get("history", {}))
	work_orders.load_save_data(data.get("work_orders", {}))
	reserves.load_save_data(data.get("reserves", {}), catalog)
	land_works.load_save_data(data.get("land_works", {}), catalog)
	stores.load_save_data(data.stores, catalog)
	gathering.load_save_data(data.gathering)
	side_finds.load_save_data(data.get("side_finds", {}))
	mining.load_save_data(data.mining)
	production.load_save_data(data.production, catalog)
	roads.load_save_data(data.roads)
	ways.load_save_data(data.ways)
	carriers.load_save_data(data.carriers, catalog)
	construction.load_save_data(data.construction, catalog)
	upgrades.load_save_data(data.get("upgrades", {}))


func _change_land() -> void:
	map.set_thawed(modifiers.get_sum(ModifierDef.Stat.THAW) > 0.0)
	map.set_fertile(modifiers.get_sum(ModifierDef.Stat.FERTILE) > 0.0)


func _on_landmark_found(hex: Vector2i) -> void:
	var landmark := map.landmarks[hex]
	storage.store_all(exploration.get_landmark_reward(landmark))
	if landmark.effect == LandmarkDef.Effect.LOOKOUT:
		map.reveal_around(hex, landmark.reach)
	landmark_found.emit(landmark)
