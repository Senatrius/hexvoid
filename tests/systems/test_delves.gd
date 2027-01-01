extends TestCase
## Delves: how far down people go by themselves, when they wait, and what comes home.

const PIT := Vector2i(1, 0)
const MINUTE := 60.0

var game := TestWorld.new(4)
var delve := game.data.add_delve()
var delves: Delves


func _init() -> void:
	game.data.add_regions()
	var rules := game.data.catalog.rules.explorers
	rules.discovery = game.data.catalog.discoveries[&"metal"]
	rules.delving_discovery = rules.discovery
	rules.rations = 12
	rules.ration_cost = game.data.amounts({&"meat": 1})
	rules.minutes_per_ration = 1.0
	game.data.catalog.rules.storage.base_capacity = 100.0


func test_they_go_as_deep_as_they_are_sure_to_win() -> void:
	_start()
	check(delves.send(3, _region(), game.world), "three go")
	check_near(delves.rations, 10.0, "two rations are for the way")
	check_near(game.get_amount(&"meat"), 64.0, "12 each")
	check_equal(game.settlement.workforce.count, 3, "three stay")
	# Strengths are 1, 2, 4 and 8.
	delves.tick(game.world, 200.0 * MINUTE)
	check(not delves.is_out(), "home again")
	check_equal(delves.get_site(PIT).deepest, 2, "beat the first guardian")
	check_equal(game.settlement.workforce.count, 6, "everyone")
	check_equal(game.world.treasures.get_all().size(), 1, "with a treasure")
	check_near(game.get_amount(&"ore"), 20.0, "and goods from two floors")


func test_they_wait_if_it_is_close() -> void:
	_make_guardian_strong()
	_start()
	delves.send(6, _region(), game.world)
	delves.tick(game.world, 30.0 * MINUTE)
	check(delves.is_waiting, "6 against 7")
	check_equal(delves.get_opponent().id, &"giant", "before the guardian")
	delves.tick(game.world, 600.0 * MINUTE)
	check(delves.is_waiting, "as long as it takes")
	delves.attack()
	check(delves.fight != null, "until the player decides")


func test_they_hold_a_floor_instead() -> void:
	_make_guardian_strong()
	delve.find_share = 0.5
	_start()
	delves.holds = true
	game.world.treasures.add(delve.treasures[0], game.world)
	delves.send(6, _region(), game.world)
	delves.tick(game.world, 200.0 * MINUTE)
	check(not delves.is_out(), "until their food ran out")
	check_equal(delves.get_site(PIT).deepest, 0, "never past the guardian")
	var copies: int = game.world.treasures._copies[delve.treasures[0]]
	check(copies > 2, "but the first floor gave %d more" % (copies - 1))
	check(not game.world.treasures.has(delve.treasures[1]), "and nothing new")


func test_losing_costs_half_and_weakens_the_guardian() -> void:
	_make_guardian_strong()
	delve.find_share = 1.0
	_start()
	game.world.treasures.add(delve.treasures[0], game.world)
	delves.send(6, _region(), game.world)
	delves.tick(game.world, 30.0 * MINUTE)
	check(delves.is_waiting, "6 against 7")
	var had := delves.finds.treasures.size()
	delves.attack()
	delves.tick(game.world, 200.0 * MINUTE)
	check_equal(game.settlement.workforce.count, 6, "nobody dies")
	check(delves.get_site(PIT).guardian_left < 1.0, "weaker for the next ones")
	check_equal(had, 1, "one on the first floor")
	check_equal(game.world.treasures._copies[delve.treasures[0]], 1, "which they dropped")


func test_camps_save_the_way_down() -> void:
	_start()
	check(not delves.has_room_for_camp(_region()), "not before a guardian is beaten")
	delves.get_site(PIT).deepest = 2
	check(delves.build_camp(_region(), game.world), "now")
	check_near(game.get_amount(&"wood"), 90.0, "paid")
	check(not delves.has_room_for_camp(_region()), "one behind every guardian")
	delves.send(6, _region(), game.world)
	delves.tick(game.world, 1.5 * MINUTE)
	check_equal(delves.floor_number, 3, "straight to the next floor")
	check_near(delve.get_camp_cost(1)[game.data.resource(&"wood")], 20.0, "the next costs more")


func test_lamps_make_a_difference() -> void:
	delve.supply = game.data.resource(&"coal")
	delve.supply_per_floor = 1.0
	delve.strength_without = 0.5
	_start()
	check_near(delves.get_wanted_supplies(2, _region(), World.HOME), 20.0, "10 floors for two")
	delves.send(2, _region(), game.world)
	check_near(delves.get_party_strength(), 1.0, "in the dark")
	delves.go_home()
	delves.tick(game.world, 10.0 * MINUTE)
	game.give({&"coal": 50})
	delves.send(2, _region(), game.world)
	check_near(delves.get_party_strength(), 2.0, "with light")
	check_near(game.get_amount(&"coal"), 30.0, "taken along")
	delves.go_home()
	delves.tick(game.world, 10.0 * MINUTE)
	check_near(game.get_amount(&"coal"), 50.0, "and back, unused")
	check_near(game.get_amount(&"meat"), 92.0, "like the food, but for the two trips")


func test_armour_to_wear_out_comes_after_what_they_wear() -> void:
	var armour := game.data.resource(&"coal")
	armour.armour_strength = 1.0
	delve.supply = armour
	delve.supply_per_floor = 0.5
	_start()
	game.give({&"coal": 5})
	check_near(delves.get_cost(2, _region(), game.settlement)[armour], 3.0, "the other three")
	delves.send(2, _region(), game.world)
	check_near(delves.arms[armour], 2.0, "one for each of them")
	check_near(game.get_amount(&"coal"), 0.0, "none are left")
	delves.go_home()
	delves.tick(game.world, 10.0 * MINUTE)
	check_near(game.get_amount(&"coal"), 5.0, "all back")


func test_all_of_it_is_saved() -> void:
	_start()
	delves.send(3, _region(), game.world)
	for minutes: float in [0.5, 1.5, 0.3, 0.1, 2.0]:
		delves.tick(game.world, minutes * MINUTE)
		var data := game.world.to_save_data()
		var loaded := World.from_save_data(data, game.data.catalog)
		check_equal(loaded.to_save_data().delves, data.delves, "at any time")
	delves.tick(game.world, 200.0 * MINUTE)
	var treasure: TreasureDef = game.world.treasures.get_all()[0]
	var again := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	check(again.treasures.has(treasure), "treasures too")


# Two on the first floor, seven on the second.
func _make_guardian_strong() -> void:
	delve.strength = 2.0
	delve.strength_growth = 3.5


func _start() -> void:
	game.start()
	delves = game.world.delves
	for region: WorldRegion in game.world.map.regions.values():
		region.is_scouted = true
	_region().place = delve
	game.settlement.workforce.count = 6
	game.give({&"knowledge": 10, &"meat": 100, &"wood": 100})
	game.settlement.storage.set_amount(&"meat", 100.0)
	game.settlement.storage.set_amount(&"wood", 100.0)
	game.settlement.storage.set_amount(&"ore", 0.0)
	game.settlement.storage.set_amount(&"coal", 0.0)
	game.world.discoveries.make(
			game.data.catalog.rules.explorers.discovery, game.settlement.storage)


func _region() -> WorldRegion:
	return game.world.map.get_region(PIT)
