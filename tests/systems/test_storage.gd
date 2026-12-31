extends TestCase

var game := TestWorld.new()


func test_what_does_not_fit_is_lost() -> void:
	game.start()
	var storage := game.settlement.storage
	var grain := game.data.resource(&"grain")
	check_equal(storage.store(grain, 900), 900.0, "fits")
	check_equal(storage.store(grain, 900), 100.0, "only the rest fits")
	check_equal(storage.get_amount(&"grain"), 1000.0, "full")


func test_each_resource_has_its_own_cap() -> void:
	game.data.resource(&"wood").storage_scale = 0.5
	game.start()
	check_equal(game.settlement.storage.get_capacity(game.data.resource(&"wood")), 500.0, "wood")
	check_equal(game.settlement.storage.get_capacity(game.data.resource(&"grain")), 1000.0, "grain")


func test_storage_buildings_raise_the_caps() -> void:
	game.data.building(&"hut").storage = StorageSpec.new()
	game.data.building(&"hut").storage.capacity = game.data.amounts({&"grain": 100})
	game.start()
	game.put(&"barn", Vector2i(1, 0))
	game.put(&"barn", Vector2i(0, 1))
	game.put(&"hut", Vector2i(-1, 0))
	var storage := game.settlement.storage
	check_equal(storage.get_capacity(game.data.resource(&"grain")), 3100.0, "1000 and 100, and 1000 for each barn")
	storage.add(&"grain", 3000)
	game.settlement.buildings.remove(Vector2i(1, 0))
	check_equal(storage.get_amount(&"grain"), 3000.0, "nothing thrown away")
	check_equal(storage.store(game.data.resource(&"grain"), 1), 0.0, "but nothing gets in")


func test_ice_caves_make_barns_better_for_food() -> void:
	var cave := LandmarkDef.new()
	cave.effect = LandmarkDef.Effect.FOOD_STORE
	cave.amount = 1.0
	game.with_landmark(Vector2i(2, 0), cave).start()
	game.put(&"barn", Vector2i(1, 0))
	var storage := game.settlement.storage
	check_equal(storage.get_capacity(game.data.resource(&"grain")), 3000.0, "counts twice")
	check_equal(storage.get_capacity(game.data.resource(&"wood")), 2000.0, "only for food")


func test_a_discovery_can_raise_the_caps() -> void:
	var metal := game.data.catalog.discoveries[&"metal"]
	metal.modifiers = [ModifierDef.new()]
	metal.modifiers[0].stat = ModifierDef.Stat.STORAGE
	metal.modifiers[0].amount = 0.5
	game.start()
	var storage := game.settlement.storage
	check_equal(storage.get_capacity(game.data.resource(&"grain")), 1000.0, "before")
	game.give({&"knowledge": 10})
	check(game.world.discoveries.make(metal, storage), "made")
	check_equal(storage.get_capacity(game.data.resource(&"grain")), 1500.0, "after")


func test_one_that_grows_costs_and_holds_as_much_as_many() -> void:
	var barn := game.data.building(&"barn")
	barn.cost = game.data.amounts({&"wood": 100})
	barn.cost_growth = 2.0
	game.start()
	var storage := game.settlement.storage
	var construction := game.settlement.construction
	var grain := game.data.resource(&"grain")
	var one := game.put(&"barn", Vector2i(1, 0))
	game.put(&"barn", Vector2i(0, 1))
	var next := construction.prices.get_building_cost(barn)
	check_equal(storage.get_capacity(grain), 3000.0, "two of them")
	game.settlement.buildings.remove(Vector2i(0, 1))

	barn.grows_in_place = true
	game.give({&"wood": 700})
	var upgrades := game.settlement.upgrades
	check_equal(upgrades.buy(one, BuyAmount.levels(1)), 1, "grows")
	check_equal(game.get_amount(&"wood"), 500.0, "for the price of a second one")
	check_equal(storage.get_capacity(grain), 3000.0, "and holds as much as two")
	check_equal(upgrades.get_cost(one.level, one), next, "then for that of a third")
	check_near(storage.get_growth(one, 1), 1.0 / 3.0, "a third more")
	check(not construction.is_known(barn), "there is only one")
	check(upgrades.get_groups([one] as Array[BuildingInstance]).is_empty(),
			"never improved together with others")


func test_older_saves_with_several_get_one_large_one() -> void:
	var barn := game.data.building(&"barn")
	game.start()
	for hex: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		game.put(&"barn", hex)
		game.settlement.construction.spending.remember(hex, game.data.amounts({&"wood": 50}))
	var data := game.world.to_save_data()
	barn.grows_in_place = true
	var settlement := World.from_save_data(data, game.data.catalog).current
	var barns := settlement.buildings.get_of_kind(barn)
	check_equal(barns.size(), 1, "one is left")
	check_equal(barns[0].level, 2, "as large as three")
	check_equal(settlement.storage.get_capacity(game.data.resource(&"grain")), 4000.0,
			"holds as much")
	check_equal(settlement.construction.spending.get_refund(barns[0].position),
			game.data.amounts({&"wood": 30}), "and gives as much back")
