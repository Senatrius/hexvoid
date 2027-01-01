class_name TestData extends RefCounted
## A tiny made-up game for the tests: a few resources, tiles and buildings with
## easy numbers. Nothing here comes from data/, so balancing never breaks a rule
## test.

var catalog := Catalog.new()


func _init() -> void:
	for id: StringName in [&"grain", &"wood", &"ore", &"coal", &"bar", &"knowledge", &"meat"]:
		_add_resource(id)
	resource(&"wood").tags = [ResourceDef.Tags.WOOD]
	resource(&"coal").tags = [ResourceDef.Tags.FUEL]
	resource(&"grain").tags = [ResourceDef.Tags.FOOD]
	resource(&"meat").tags = [ResourceDef.Tags.FOOD]
	resource(&"meat").replaces = resource(&"grain")
	resource(&"ore").dig_seconds = 10.0
	resource(&"coal").dig_seconds = 5.0
	_add_tiles()
	_add_buildings()
	_add_discoveries()
	_add_rules()


func resource(id: StringName) -> ResourceDef:
	return catalog.resources[id]


func building(id: StringName) -> BuildingDef:
	return catalog.buildings[id]


func tile(id: StringName) -> TileDef:
	return catalog.tiles[id]


## Rocky ground that gives ore, for tests about it.
func add_rocks() -> TileDef:
	var rocks := TileDef.new()
	rocks.id = &"rocks"
	rocks.origin = TileDef.Origin.ROCKS
	rocks.yields = amounts({&"ore": 1})
	catalog.add(rocks)
	return rocks


## Fish in the water, and a hut on the shore that catches them.
func add_fish() -> TileDef:
	var fish := TileDef.new()
	fish.id = &"fish"
	fish.origin = TileDef.Origin.WATERS
	fish.grow_seconds = 10.0
	fish.capacity = 3
	fish.yields = amounts({&"meat": 4})
	catalog.add(fish)
	var fishery := _add_building(&"fishery", BuildingDef.Placement.SHORE, {&"grain": 10})
	fishery.gathering = _gathering([fish])
	return fish


## A vent that warms the land within 1 hex for 60 coal a minute.
func add_vent() -> BuildingDef:
	var vent := _add_building(&"vent", BuildingDef.Placement.COLD, {&"grain": 10})
	vent.warms_land = 1
	vent.upkeep = amounts({&"coal": 60})
	return vent


func add_channel() -> BuildingDef:
	var channel := _add_building(&"channel", BuildingDef.Placement.WATERWAY, {&"grain": 10})
	channel.carries_water = true
	return channel


## A project on two hexes with two stages: 10 wood, then 20 grain and 5 ore.
func add_project() -> ProjectDef:
	var project := ProjectDef.new()
	project.id = &"wonder"
	project.shape = [Vector2i.ZERO, Vector2i(1, 0)]
	for cost: Dictionary in [{&"wood": 10}, {&"grain": 20, &"ore": 5}]:
		var stage := ProjectStage.new()
		stage.cost = amounts(cost)
		project.stages.append(stage)
	project.modifiers = [modifier(ModifierDef.Stat.WORK_SPEED, 1.0)]
	catalog.add(project)
	return project


## A ruin over two hexes that can lie in any region.
func add_wonder() -> WonderDef:
	var wonder := WonderDef.new()
	wonder.id = &"old_ruin"
	wonder.shape = [Vector2i.ZERO, Vector2i(1, 0)]
	var stage := ProjectStage.new()
	stage.cost = amounts({&"wood": 10})
	wonder.stages = [stage]
	catalog.add(wonder)
	return wonder


## A delve with a guardian on every second floor and two treasures: one for farms, one
## for mines.
func add_delve() -> DelveDef:
	var delve := DelveDef.new()
	delve.id = &"pit"
	# Put down by hand.
	delve.min_distance = 40
	delve.minutes_per_floor = 1.0
	delve.strength = 1.0
	delve.strength_growth = 2.0
	delve.guardian_every = 2
	delve.goods = amounts({&"ore": 0.1})
	delve.camp_cost = amounts({&"wood": 10})
	delve.find_share = 0.0
	delve.find_share_growth = 0.0
	for id: StringName in [&"rats", &"giant"]:
		var guard := GuardDef.new()
		guard.id = id
		guard.only_below = true
		(delve.guards if id == &"rats" else delve.guardians).append(guard)
	for id: StringName in [&"farm", &"mine"]:
		var treasure := TreasureDef.new()
		treasure.id = StringName("%s_charm" % id)
		treasure.fits_into = [id]
		treasure.modifiers = [modifier(ModifierDef.Stat.OUTPUT, 0.4)]
		treasure.effect = "{percent}% more"
		catalog.add(treasure)
		delve.treasures.append(treasure)
	catalog.add(delve)
	return delve


## A megaproject over two regions. One part takes 10 wood, the other 20 grain.
func add_megaproject() -> MegaprojectDef:
	var megaproject := MegaprojectDef.new()
	megaproject.id = &"tower"
	for cost: Dictionary in [{&"wood": 10}, {&"grain": 20}]:
		var part := MegaprojectPart.new()
		part.offset = Vector2i(megaproject.parts.size(), 0)
		part.cost = amounts(cost)
		part.modifiers = [modifier(ModifierDef.Stat.WORK_SPEED, 0.5)]
		megaproject.parts.append(part)
	megaproject.modifiers = [modifier(ModifierDef.Stat.WORK_SPEED, 2.0)]
	catalog.add(megaproject)
	return megaproject


## A road that takes 10 ore for every region and has to join two settlements.
func add_world_road() -> MegaprojectDef:
	var road := MegaprojectDef.new()
	road.id = &"road"
	road.kind = MegaprojectDef.Kind.ROAD
	road.region_cost = amounts({&"ore": 10})
	road.settlements_to_join = 2
	road.modifiers = [modifier(ModifierDef.Stat.WAGON_LOAD, 4.0)]
	catalog.add(road)
	return road


## A world two regions wide around home, all of it land. The sea is a kind too, but
## only comes with a share of it.
func add_regions() -> void:
	for id: StringName in [&"cold_land", &"warm_land", &"sea"]:
		var kind := RegionDef.new()
		kind.id = id
		kind.display_name = String(id)
		kind.name_starts = ["North", "South", "East", "West", "Far"]
		kind.name_ends = ["ham", "ton", "ford", "dale", "wick"]
		kind.climates = [TerrainMap.Climate.TEMPERATE]
		kind.ores = [resource(&"ore"), resource(&"coal")]
		kind.fewest_ores = 1
		kind.most_ores = 2
		kind.soil_weights = {TerrainMap.Soil.NORMAL: 1.0}
		catalog.add(kind)
	catalog.regions[&"cold_land"].latitude_to = 0.5
	catalog.regions[&"warm_land"].latitude_from = 0.5
	catalog.regions[&"sea"].place = RegionDef.Place.SEA
	var speciality := SpecialityDef.new()
	speciality.id = &"good_land"
	speciality.regions = [catalog.regions[&"cold_land"], catalog.regions[&"warm_land"]]
	catalog.add(speciality)
	var rules := catalog.rules.world
	rules.radius = 3
	rules.region_size = 200
	rules.settlement_distance = 1
	rules.first_sight = 3
	rules.scouted_around_target = 0
	rules.scouted_along_way = 0
	rules.sea_share = 0.0
	rules.highland_share = 0.0
	rules.scout_minutes = 10.0
	rules.scout_cost = amounts({&"grain": 10})
	rules.scout_reward = amounts({&"knowledge": 5})


## Amounts by resource, written with ids.
func amounts(by_id: Dictionary) -> Dictionary[ResourceDef, float]:
	var result: Dictionary[ResourceDef, float] = {}
	for id: StringName in by_id:
		result[resource(id)] = float(by_id[id])
	return result


static func modifier(stat: ModifierDef.Stat, amount: float,
		targets: Array[StringName] = []) -> ModifierDef:
	var result := ModifierDef.new()
	result.stat = stat
	result.amount = amount
	result.targets = targets
	return result


func _add_resource(id: StringName) -> void:
	var def := ResourceDef.new()
	def.id = id
	def.display_name = id
	def.storage_scale = 1.0
	def.trade_value = 1.0
	catalog.add(def)


func _add_tiles() -> void:
	var field := TileDef.new()
	field.id = &"field"
	field.allowed_ground = [TerrainMap.Ground.SOIL]
	field.allowed_soil = [TerrainMap.Soil.POOR, TerrainMap.Soil.NORMAL, TerrainMap.Soil.RICH]
	field.allowed_climate = TerrainMap.CLIMATE_ORDER.duplicate()
	field.cost = amounts({&"grain": 10})
	field.cost_growth = 2.0
	field.cost_growth_per_gatherer = 3.0
	field.grow_seconds = 10.0
	field.clicks = 5
	field.needs_gatherer = true
	field.yields = amounts({&"grain": 2})
	field.soil_growth = {TerrainMap.Soil.POOR: 0.5, TerrainMap.Soil.RICH: 2.0}
	field.climate_growth = {TerrainMap.Climate.COLD: 0.5}
	field.work_seconds = 2.0
	catalog.add(field)
	var forest := TileDef.new()
	forest.id = &"forest"
	forest.origin = TileDef.Origin.FORESTS
	forest.grow_seconds = 20.0
	forest.clicks = 10
	forest.yields = amounts({&"wood": 1})
	forest.clearing_yield = amounts({&"wood": 4})
	forest.work_seconds = 4.0
	catalog.add(forest)
	var game := TileDef.new()
	game.id = &"game"
	game.origin = TileDef.Origin.FORESTS
	game.grow_seconds = 100.0
	game.capacity = 3
	game.yields = amounts({&"meat": 5})
	game.work_seconds = 10.0
	catalog.add(game)


func _add_buildings() -> void:
	var farm := _add_building(&"farm", BuildingDef.Placement.ANY, {&"grain": 20})
	farm.gathering = _gathering([tile(&"field")])
	farm.level_price = 10.0
	var camp := _add_building(&"camp", BuildingDef.Placement.ANY, {&"grain": 30, &"wood": 10})
	camp.gathering = _gathering([tile(&"forest")])
	var cabin := _add_building(&"cabin", BuildingDef.Placement.ANY, {&"grain": 30})
	cabin.gathering = _gathering([tile(&"game")])
	var mine := _add_building(&"mine", BuildingDef.Placement.DEPOSIT, {&"grain": 40})
	mine.gathering = _gathering([])
	mine.gathering.digs_deposit = true
	var hut := _add_building(&"hut", BuildingDef.Placement.SETTLEMENT, {&"wood": 10})
	hut.housing = HousingSpec.new()
	hut.pop_capacity = 2
	hut.warmth = 0.1
	hut.upkeep = amounts({&"grain": 60, &"wood": 6})
	var house := _add_building(&"house", BuildingDef.Placement.SETTLEMENT, {&"wood": 50})
	house.tier = 2
	house.housing = HousingSpec.new()
	house.pop_capacity = 5
	hut.tier_upgrade = house
	var smelt := RecipeDef.new()
	smelt.id = &"smelt"
	smelt.input = amounts({&"ore": 2, &"coal": 1})
	smelt.output = amounts({&"bar": 1})
	smelt.seconds = 10.0
	smelt.clicks = 4
	catalog.add(smelt)
	var write := RecipeDef.new()
	write.id = &"write"
	write.input = amounts({&"grain": 3})
	write.output = amounts({&"knowledge": 1})
	write.seconds = 5.0
	catalog.add(write)
	var smith := _add_building(&"smith", BuildingDef.Placement.ANY, {&"grain": 50})
	smith.placement_rules.append(BuildingDef.Placement.SETTLEMENT)
	smith.production = ProductionSpec.new()
	smith.production.recipes = [smelt, write]
	var barn := _add_building(&"barn", BuildingDef.Placement.SETTLEMENT, {&"wood": 20})
	barn.storage = StorageSpec.new()
	barn.storage.share = 1.0


func _add_building(id: StringName, rule: BuildingDef.Placement, cost: Dictionary) -> BuildingDef:
	var def := BuildingDef.new()
	def.id = id
	def.display_name = id
	def.tier = 1
	def.reveal_radius = 2
	def.placement_rules = [rule]
	def.cost = amounts(cost)
	def.cost_growth = 2.0
	catalog.add(def)
	return def


func _gathering(tiles: Array[TileDef]) -> GatheringSpec:
	var spec := GatheringSpec.new()
	spec.tile_range = 2
	spec.resource_tiles = tiles
	return spec


func _add_discoveries() -> void:
	var start := DiscoveryDef.new()
	start.id = &"start"
	start.is_given = true
	catalog.add(start)
	var metal := DiscoveryDef.new()
	metal.id = &"metal"
	metal.hex = Vector2i(1, 0)
	metal.discovery_req = [start]
	metal.cost = amounts({&"knowledge": 10})
	metal.modifiers = [modifier(ModifierDef.Stat.WORK_SPEED, 0.5, [&"production"])]
	catalog.add(metal)
	var steel := DiscoveryDef.new()
	steel.id = &"steel"
	steel.hex = Vector2i(2, 0)
	steel.discovery_req = [metal]
	catalog.add(steel)
	var axes := ResearchDef.new()
	axes.id = &"axes"
	axes.cost = amounts({&"bar": 10})
	axes.cost_growth = 2.0
	axes.max_level = 3
	axes.modifiers = [modifier(ModifierDef.Stat.WORK_SPEED, 0.5, [&"camp"])]
	catalog.add(axes)


func _add_rules() -> void:
	var rules := GameRules.new()
	# Not in the catalog, because nobody can build one.
	rules.camp = BuildingDef.new()
	rules.camp.id = &"center"
	rules.camp.tier = 1
	rules.camp.pop_capacity = 2
	rules.camp.warmth = 0.2
	rules.workers = WorkerRules.new()
	rules.workers.cost = amounts({&"grain": 10})
	rules.workers.cost_growth = 2.0
	rules.homes = HomeRules.new()
	rules.homes.climate_heating = {TerrainMap.Climate.COLD: 2.0}
	rules.buildings = BuildingRules.new()
	rules.buildings.speed_per_level = 0.1
	rules.buildings.level_cost_growth = 1.5
	rules.storage = StorageRules.new()
	rules.storage.base_capacity = 1000.0
	rules.transport = TransportRules.new()
	rules.transport.carrier_load = 10
	rules.transport.carrier_speed = 1.0
	rules.transport.store_loads = 4
	rules.transport.road_wear = 5.0
	rules.exploration = ExplorationRules.new()
	rules.exploration.camp_sight = 6
	rules.exploration.starting_tile = tile(&"field")
	rules.exploration.ruins_reward = amounts({&"grain": 10})
	rules.exploration.ruins_reward_growth = 3.0
	rules.exploration.cave_cost = amounts({&"grain": 100})
	rules.exploration.cave_cost_growth = 2.0
	rules.exploration.cave_reward = amounts({&"knowledge": 5})
	rules.exploration.new_climate_reward = amounts({&"knowledge": 7})
	rules.exploration.lookout_reward = amounts({&"knowledge": 1})
	rules.travellers = TravellerRules.new()
	rules.travellers.currency = resource(&"grain")
	rules.travellers.knowledge = resource(&"knowledge")
	rules.travellers.prospector_wants = resource(&"bar")
	rules.travellers.guide_wants = resource(&"wood")
	rules.sky = SkyRules.new()
	rules.world = WorldRules.new()
	rules.trade = TradeRules.new()
	rules.explorers = ExplorerRules.new()
	rules.outposts = OutpostRules.new()
	catalog.rules = rules
