extends TestCase

const SITE := Vector2i(1, 0)

var game := TestWorld.new()
var construction: Construction


func test_building_pays_reveals_and_clears() -> void:
	game.with_forests([SITE])
	_start({&"wood": 15})
	check(construction.build(game.data.building(&"hut"), SITE), "built")
	check_equal(game.get_amount(&"wood"), 9.0, "15 - 10 + 4 from the trees")
	check(game.settlement.buildings.get_at(SITE).is_in_town, "part of the town")
	check(not construction.build(game.data.building(&"hut"), Vector2i(0, 1)), "20 is too much")
	check_equal(game.settlement.buildings.count(game.data.building(&"hut")), 1, "nothing built")


func test_buildings_extend_the_view() -> void:
	game.data.catalog.rules.exploration.camp_sight = 3
	game.data.building(&"farm").reveal_radius = 3
	_start({&"grain": 100})
	check(not game.settlement.map.revealed.has(Vector2i(6, 0)), "hidden")
	construction.build(game.data.building(&"farm"), Vector2i(2, 0) + Vector2i(1, -1))
	check(game.settlement.map.revealed.has(Vector2i(5, 0)), "seen from the farm")


func test_only_known_buildings_can_be_built() -> void:
	game.data.building(&"smith").discovery_req = [game.data.catalog.discoveries[&"metal"]]
	game.data.building(&"barn").built_after = game.data.building(&"hut")
	_start({&"grain": 500})
	var smith := game.data.building(&"smith")
	check(not construction.is_known(smith), "needs a discovery")
	game.give({&"knowledge": 10})
	game.world.discoveries.make(game.data.catalog.discoveries[&"metal"], game.settlement.storage)
	check(construction.is_known(smith), "discovered")
	var barn := game.data.building(&"barn")
	check(not construction.is_known(barn), "nobody has seen wood yet")
	game.give({&"wood": 100})
	check(not construction.is_known(barn), "needs a hut first")
	game.put(&"hut", SITE)
	check(construction.is_known(barn), "hut stands")
	game.settlement.storage.set_amount(&"wood", 0)
	check(construction.is_known(barn), "still known with nothing left")


func test_rebuilding_keeps_what_belongs_to_the_building() -> void:
	_start({&"wood": 60})
	var hut := game.put(&"hut", SITE)
	hut.level = 3
	check(not construction.build(game.data.building(&"house"), Vector2i(0, 1)), "only by rebuilding")
	check_equal(construction.get_rebuildable_hexes(), [SITE] as Array[Vector2i], "on offer")
	check(construction.rebuild(SITE), "rebuilt")
	check(hut.definition == game.data.building(&"house"), "a house now")
	check_equal(hut.level, 3, "keeps its levels")
	check_equal(game.get_amount(&"wood"), 10.0, "paid")
	check(construction.get_next_tier(SITE) == null, "nothing better")


func test_what_a_discovery_promises_is_shown_at_once() -> void:
	_start({&"wood": 60})
	game.put(&"hut", SITE)
	var house := game.data.building(&"house")
	var bar := game.data.resource(&"bar")
	house.cost[bar] = 5.0
	check(construction.get_next_tier(SITE) == null, "nobody told about it, and bars are unknown")
	var metal: DiscoveryDef = game.data.catalog.discoveries[&"metal"]
	house.discovery_req = [metal]
	check(construction.get_next_tier(SITE) == null, "not discovered yet")
	game.give({&"knowledge": 10})
	game.world.discoveries.make(metal, game.settlement.storage)
	check_equal(construction.get_next_tier(SITE), house, "shown right after")
	check_equal(construction.get_unseen_costs(house), [bar] as Array[ResourceDef], "says why not")
	check(not construction.can_rebuild(SITE), "bars are still needed")


func test_planting() -> void:
	_start({&"grain": 100})
	var field := game.data.tile(&"field")
	check(not construction.plant(field, Vector2i(2, 0)), "no farm")
	game.put(&"farm", SITE)
	check(construction.plant(field, Vector2i(2, 0)), "planted")
	check_equal(game.get_amount(&"grain"), 90.0, "paid")
	check(game.settlement.land.has(field, Vector2i(2, 0)), "there")


func test_taking_down_gives_a_share_back() -> void:
	_start({&"grain": 100})
	construction.build(game.data.building(&"farm"), SITE)
	var farm := game.settlement.buildings.get_at(SITE)
	farm.worker_count = 1
	game.settlement.workforce.count = 1
	game.settlement.upgrades.buy(farm, BuyAmount.levels(1))
	check_equal(game.get_amount(&"grain"), 70.0, "farm 20, upgrade 10")
	check(construction.demolish(SITE), "taken down")
	check_equal(game.get_amount(&"grain"), 76.0, "a fifth of 30")
	check_equal(game.settlement.workforce.get_idle_count(), 1, "its worker is idle")


func test_some_things_have_to_stay() -> void:
	_start({})
	check_equal(construction.get_problem(TestWorld.FIELD), Construction.Problem.LAST_FIELD, "field")
	check_equal(construction.get_problem(SITE), Construction.Problem.NOTHING_THERE, "empty")
	game.put(&"hut", SITE)
	game.settlement.workforce.count = 3
	check_equal(construction.get_problem(SITE), Construction.Problem.WORKERS_NEED_ROOM, "full hut")
	check(not construction.demolish(SITE), "stays")
	game.settlement.workforce.count = 2
	check(construction.demolish(SITE), "the camp has room for two")


func test_a_new_climate_teaches_once() -> void:
	_start({&"grain": 500})
	game.put(&"farm", SITE)
	for hex: Vector2i in [Vector2i(0, -4), Vector2i(2, -4)]:
		construction.build(game.data.building(&"farm"), hex)
	check_equal(game.settlement.buildings.count(game.data.building(&"farm")), 3, "both built")
	check_equal(game.get_amount(&"knowledge"), 7.0, "only the first")


func test_old_delves_start_one_tier_higher() -> void:
	var delve := LandmarkDef.new()
	delve.effect = LandmarkDef.Effect.OLD_DELVE
	delve.reach = 0
	var deep := BuildingDef.new()
	deep.id = &"deep"
	deep.tier = 2
	deep.gathering = game.data.building(&"mine").gathering
	game.data.building(&"mine").tier_upgrade = deep
	game.with_deposit(Vector2i(4, 0), &"ore").with_landmark(Vector2i(4, 0), delve)
	_start({&"grain": 100})
	check(construction.build(game.data.building(&"mine"), Vector2i(4, 0)), "built")
	check(game.settlement.buildings.get_at(Vector2i(4, 0)).definition == deep, "deep already")
	check_equal(game.get_amount(&"grain"), 60.0, "for the plain price")


func _start(stock: Dictionary) -> void:
	construction = game.start().settlement.construction
	game.give(stock)
