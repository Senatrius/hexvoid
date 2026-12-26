class_name Settlement extends RefCounted
## One settlement. Creates its systems, runs them in the right order and saves
## them. Holds no rules of its own: each is in the file of the system it belongs to.
##
## Systems get the parts they need, never the settlement itself. That keeps them
## testable on their own, and keeps this file small.

var buildings: Buildings
var storage: CampStorage
var land: Land
var workforce: Workforce
var heating: Heating
var land_works: LandWorks
var sight: Sight
var upkeep: Upkeep
var work_speed: WorkSpeed
var stores: Stores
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


func _init(camp_hex: Vector2i, map: WorldMap, modifiers: Modifiers, discoveries: Discoveries,
		projects: Projects, catalog: Catalog) -> void:
	var rules := catalog.rules
	buildings = Buildings.new(camp_hex)
	buildings.build(rules.camp, camp_hex)
	storage = CampStorage.new(buildings, map, projects, rules.storage)
	land = Land.new(catalog.tiles.values(), map, buildings, modifiers)
	workforce = Workforce.new(buildings, storage, modifiers, rules.workers)
	heating = Heating.new(map, buildings, modifiers, rules.homes)
	upkeep = Upkeep.new(buildings, storage, workforce, heating, modifiers, catalog)
	land_works = LandWorks.new(map, buildings, upkeep)
	work_speed = WorkSpeed.new(upkeep, modifiers, rules.buildings)
	stores = Stores.new(buildings, modifiers, rules.transport)
	gathering = Gathering.new(buildings, land, stores, work_speed)
	mining = Mining.new(map, buildings, stores, work_speed, catalog.get_deposits())
	production = Production.new(
			buildings, storage, stores, upkeep, work_speed, modifiers, discoveries)
	steady_income = SteadyIncome.new(buildings, storage)
	goods = BuildingGoods.new(mining, production)
	roads = Roads.new(map.lasting_roads, rules.transport)
	ways = Ways.new(map, buildings, land, roads, modifiers, goods, rules.transport)
	production.recipe_changed.connect(ways.forget)
	carriers = Carriers.new(buildings, storage, stores, ways, roads, production, upkeep)
	sight = Sight.new(map, buildings, modifiers, rules.exploration)
	construction = Construction.new(map, buildings, land, storage, workforce, discoveries,
			projects, modifiers, sight, rules)
	upgrades = BuildingUpgrades.new(storage, construction.spending, goods, rules.buildings)
	sight.look_from_all()


## Call with a fixed timestep. Upkeep comes before production, so homes take what
## they need before anything is crafted.
func tick(delta: float) -> void:
	roads.tick(delta)
	land.tick(delta)
	upkeep.tick(delta)
	land_works.tick(delta)
	gathering.tick(delta)
	mining.tick(delta)
	carriers.tick(delta)
	production.tick(delta)
	steady_income.tick(delta)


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
		"camp": buildings.center,
		"buildings": buildings.to_save_data(),
		"storage": storage.to_save_data(),
		"land": land.to_save_data(),
		"workforce": workforce.to_save_data(),
		"upkeep": upkeep.to_save_data(),
		"land_works": land_works.to_save_data(),
		"stores": stores.to_save_data(),
		"gathering": gathering.to_save_data(),
		"mining": mining.to_save_data(),
		"production": production.to_save_data(),
		"roads": roads.to_save_data(),
		"ways": ways.to_save_data(),
		"carriers": carriers.to_save_data(),
		"construction": construction.to_save_data(),
	}


## Buildings come first, because the others look things up there.
func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	buildings.load_save_data(data.buildings, catalog)
	storage.load_save_data(data.storage)
	land.load_save_data(data.land)
	workforce.load_save_data(data.workforce)
	upkeep.load_save_data(data.upkeep, catalog)
	land_works.load_save_data(data.get("land_works", {}), catalog)
	stores.load_save_data(data.stores, catalog)
	gathering.load_save_data(data.gathering)
	mining.load_save_data(data.mining)
	production.load_save_data(data.production, catalog)
	roads.load_save_data(data.roads)
	ways.load_save_data(data.ways)
	carriers.load_save_data(data.carriers, catalog)
	construction.load_save_data(data.construction, catalog)
