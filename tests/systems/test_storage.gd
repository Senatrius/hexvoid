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
