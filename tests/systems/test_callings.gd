extends TestCase
## Callings: what a settlement away from home can live from, and what that changes.

const EAST := Vector2i(2, 0)

var game := TestWorld.new(4)
var weavers := CallingDef.new()
var miners := CallingDef.new()
var camp := OutpostDef.new()
var town: Settlement


func _init() -> void:
	game.data.add_regions()
	var catalog := game.data.catalog
	catalog.rules.world.calling_change_cost = game.data.amounts({&"wood": 100})
	catalog.rules.outposts.wagon_load = 100.0
	catalog.rules.outposts.minutes_per_region = 5.0
	catalog.rules.storage.base_capacity = 500.0
	camp.id = &"camp_out_there"
	camp.regions = [catalog.regions[&"warm_land"]]
	camp.gathers = game.data.resource(&"ore")
	camp.per_minute = 1.0
	catalog.add(camp)
	weavers.id = &"weavers"
	weavers.outposts = [camp]
	weavers.modifiers = [game.data.modifier(ModifierDef.Stat.WORK_SPEED, 1.0),
			game.data.modifier(ModifierDef.Stat.BUILD_PRICE, -0.5)]
	weavers.modifiers[1].targets = [&"hut"]
	miners.id = &"miners"
	for calling: CallingDef in [weavers, miners]:
		calling.workshop = catalog.buildings[&"hut"]
		calling.regions = [catalog.regions[&"warm_land"]]
		catalog.add(calling)


func test_the_land_decides_what_there_is_to_choose() -> void:
	_start()
	check_equal(_callings().get_choices(EAST), [weavers, miners], "what suits warm land")
	check(_callings().get_choices(World.HOME).is_empty(), "home makes everything itself")
	miners.only_by_sea = true
	check_equal(_callings().get_choices(EAST), [weavers], "no sea there")
	miners.only_by_sea = false
	game.world.map.get_region(EAST).kind = game.data.catalog.regions[&"cold_land"]
	check(not _callings().take_up(weavers, town), "not on cold land")


func test_nobody_chooses_what_they_cannot_do_yet() -> void:
	_start()
	miners.workshop = BuildingDef.new()
	miners.workshop.discovery_req = [game.data.catalog.discoveries[&"steel"]]
	check_equal(_callings().get_choices(EAST), [weavers], "not without the discovery")


func test_it_counts_only_there() -> void:
	_start()
	var hut: BuildingDef = game.data.catalog.buildings[&"hut"]
	var before := Amounts.total(town.construction.prices.get_building_cost(hut))
	check(_callings().take_up(weavers, town), "taken up")
	check_near(town.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED), 2.0, "faster there")
	check_near(game.world.settlements[0].modifiers.get_factor(ModifierDef.Stat.WORK_SPEED), 1.0,
			"as before at home")
	check_near(Amounts.total(town.construction.prices.get_building_cost(hut)), before * 0.5,
			"half the price", 1.0)


func test_only_the_first_choice_is_free() -> void:
	_start()
	check(_callings().take_up(weavers, town), "free")
	check(not _callings().take_up(weavers, town), "once is enough")
	town.storage.set_amount(&"wood", 50.0)
	check(not _callings().take_up(miners, town), "too dear")
	town.storage.set_amount(&"wood", 150.0)
	check(_callings().take_up(miners, town), "now it isn't")
	check_near(town.storage.get_amount(&"wood"), 50.0, "paid")
	check_near(town.modifiers.get_factor(ModifierDef.Stat.WORK_SPEED), 1.0, "the old one is gone")


func test_its_outposts_bring_more_and_can_be_redirected() -> void:
	_start()
	var outposts := game.world.outposts
	var outpost := Outpost.new()
	outpost.definition = camp
	outpost.hex = Vector2i(3, 0)
	outpost.home = World.HOME
	outpost.is_built = true
	outposts.all.append(outpost)
	_callings().take_up(weavers, town)
	check_near(outposts.get_gathered_per_minute(outpost), 1.0, "nothing extra for home")
	outpost.is_homeward = true
	outpost.cargo = 7.0
	check(outposts.redirect(outpost, EAST), "sent elsewhere")
	check(not outposts.redirect(outpost, EAST), "it goes there already")
	check_near(outposts.get_gathered_per_minute(outpost), 2.0, "twice as much")
	outposts.tick(game.world, 300.0)
	check_near(town.storage.get_amount(&"ore"), 7.0, "nothing was lost on the way")


func test_it_is_saved() -> void:
	_start()
	_callings().take_up(weavers, town)
	var again := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check_equal(again.callings.get_calling(EAST), weavers, "remembered")
	check_near(again.get_settlement(EAST).modifiers.get_factor(ModifierDef.Stat.WORK_SPEED), 2.0,
			"and it counts")


func test_settlers_choose_before_they_leave() -> void:
	_start()
	var plan := ExpeditionPlan.new()
	var region := game.world.map.get_region(Vector2i(-2, 0))
	check(not game.world.expeditions.has_purpose(plan, region, game.world), "what for?")
	plan.calling = miners
	check(game.world.expeditions.has_purpose(plan, region, game.world), "for mining")
	var founded := game.world.settle(region.hex, World.HOME, miners)
	check_equal(_callings().get_calling(founded.region), miners, "from the first day")
	check_equal(_callings().get_cost(founded.region),
			game.data.amounts({&"wood": 100}), "that was the free choice")


func test_settlers_put_up_what_they_need() -> void:
	var catalog := game.data.catalog
	catalog.rules.world.first_buildings = [catalog.buildings[&"hut"], catalog.buildings[&"farm"]]
	catalog.rules.world.first_fields = 3
	weavers.first_buildings = [catalog.buildings[&"smith"]]
	_start()
	var founded := game.world.settle(Vector2i(-2, 0), World.HOME, weavers)
	for id: StringName in [&"hut", &"farm", &"smith"]:
		check_equal(founded.buildings.count(catalog.buildings[id]), 1, "a %s" % id)
	check(founded.land.count_planted() >= 3, "and fields")
	check_equal(game.settlement.buildings.count(catalog.buildings[&"hut"]), 0, "not at home")


func test_a_place_of_learning_sends_knowledge_home() -> void:
	weavers.sends_knowledge_home = true
	game.data.catalog.rules.travellers.knowledge = game.data.resource(&"knowledge")
	_start()
	_callings().take_up(weavers, town)
	town.storage.add(&"knowledge", 40.0)
	game.world.tick(0.1)
	check_near(town.storage.get_amount(&"knowledge"), 0.0, "gone from there")
	check_near(game.settlement.storage.get_amount(&"knowledge"), 40.0, "and at home")


func test_trading_posts_fill_more_on_wagons() -> void:
	weavers.wagon_share = 0.5
	_start()
	check_equal(_callings().get_wagon_factor(World.HOME, EAST), 1.0, "as always")
	_callings().take_up(weavers, town)
	check_equal(_callings().get_wagon_factor(World.HOME, EAST), 1.5, "to there")
	check_equal(_callings().get_wagon_factor(EAST, World.HOME), 1.5, "and from there")


func _start() -> void:
	game.start()
	for region: WorldRegion in game.world.map.regions.values():
		region.is_scouted = true
		region.is_seen = true
		region.kind = game.data.catalog.regions[&"warm_land"]
	town = game.world.settle(EAST, World.HOME)


func _callings() -> Callings:
	return game.world.callings
