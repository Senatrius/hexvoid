extends TestCase

const Kind := TravellerDef.Kind

var game := TestWorld.new()
var visits: TravellerVisits


func test_they_come_to_a_market_and_leave_again() -> void:
	_add(Kind.WORKER)
	_start()
	visits.tick(game.world, 1000.0)
	check(visits.here.is_empty(), "nowhere to stay")
	game.data.building(&"barn").stalls = 1
	game.put(&"barn", Vector2i(1, 0))
	visits.tick(game.world, 1000.0)
	check_equal(visits.here.size(), 1, "someone comes")
	visits.tick(game.world, 500.0)
	check_equal(visits.here.size(), 1, "and takes their time")
	visits.tick(game.world, 101.0)
	check(visits.here.is_empty(), "but leaves in the end")
	check_equal(visits.memories.values()[0].visits, 1, "remembers the visit")
	check_equal(visits.memories.values()[0].goodwill, 0, "without hard feelings")


func test_a_market_has_room_for_one_of_each_kind_per_stall() -> void:
	game.data.building(&"barn").stalls = 2
	for kind in [Kind.WORKER, Kind.TEACHER, Kind.BLESSING]:
		_add(kind).names = ["Ann", "Bob"]
	_start()
	game.put(&"barn", Vector2i(1, 0))
	for i in 3:
		visits.tick(game.world, visits.seconds_to_next)
	check_equal(visits.here.size(), 2, "two stalls")
	check(visits.here[0].definition != visits.here[1].definition, "different kinds")


func test_someone_comes_soon_after_a_break() -> void:
	_start()
	visits.seconds_to_next = 300.0
	game.world.pass_time(100.0)
	check_near(visits.seconds_to_next, 200.0, "a short one just passes")
	game.world.pass_time(10000.0)
	check_near(visits.seconds_to_next, 10.0, "a long one")


func test_an_inn_keeps_guests_longer_and_while_away() -> void:
	game.data.building(&"barn").stalls = 1
	game.data.building(&"house").housing.accept_travellers = true
	var wanderer := _add(Kind.WORKER)
	_start()
	game.put(&"barn", Vector2i(1, 0))
	visits.here = [visits.make_offer(wanderer, "Ann", game.world)]
	check_near(visits.here[0].seconds_left, 600.0, "ten minutes without an inn")
	game.world.pass_time(100.0)
	check(visits.here.is_empty(), "nobody waits outside")
	game.put(&"house", Vector2i(-1, 0))
	visits.here = [visits.make_offer(wanderer, "Ann", game.world)]
	check_near(visits.here[0].seconds_left, 1800.0, "three times as long")
	game.world.pass_time(100000.0)
	check_equal(visits.here.size(), 1, "waits inside")
	var loaded := World.from_save_data(game.world.to_save_data(), game.data.catalog)
	var guest := loaded.visits.here[0]
	check_equal([guest.definition, guest.person, guest.joins_as_worker, guest.wants],
			[wanderer, "Ann", true, visits.here[0].wants], "even in a save")


func test_older_saves_only_remember_people() -> void:
	var wanderer := _add(Kind.WORKER)
	_start()
	visits.load_save_data({"traveller0/Ann": {"visits": 2, "goodwill": 1}}, game.data.catalog)
	check_equal(visits.get_memory(wanderer, "Ann").visits, 2, "visits")


func test_a_guide_leaves_once_the_place_is_found() -> void:
	game.data.catalog.rules.exploration.camp_sight = 3
	game.data.building(&"barn").stalls = 1
	game.layout.ruins = {Vector2i(0, 5): true}
	var guide := _add(Kind.GUIDE)
	_start()
	game.put(&"barn", Vector2i(1, 0))
	visits.here = [visits.make_offer(guide, "Ann", game.world)]
	visits.seconds_to_next = 1000.0
	visits.tick(game.world, 1.0)
	check_equal(visits.here.size(), 1, "waits")
	game.settlement.map.reveal_around(Vector2i(0, 5), 0)
	visits.tick(game.world, 1.0)
	check(visits.here.is_empty(), "nothing left to show")


func test_a_wanderer_joins_if_there_is_room() -> void:
	var wanderer := _add(Kind.WORKER)
	_start()
	game.give({&"grain": 100})
	visits.here = [visits.make_offer(wanderer, "Ann", game.world)]
	check(visits.accept(visits.here[0], game.world), "accepted")
	check_equal(game.settlement.workforce.count, 1, "one more")
	check(game.get_amount(&"grain") < 100.0, "for food")
	game.settlement.workforce.count = 2
	check(visits.make_offer(wanderer, "Ann", game.world) == null, "no room, no visit")


func test_sellers_only_sell_known_goods_that_fit() -> void:
	var seller := _add(Kind.SELLER)
	_start()
	game.give({&"grain": 500, &"wood": 5, &"knowledge": 5})
	check(visits.make_offer(seller, "Ann", game.world) == null, "nothing to sell")
	game.give({&"ore": 5})
	var visit := visits.make_offer(seller, "Ann", game.world)
	check_equal(visit.gives.keys(), [game.data.resource(&"ore")], "ore, never knowledge")
	game.settlement.storage.set_amount(&"ore", 1000)
	check(visits.make_offer(seller, "Ann", game.world) == null, "no room for more")


func test_traders_take_the_most_and_give_the_least() -> void:
	var trader := _add(Kind.TRADER)
	_start()
	game.give({&"grain": 200, &"ore": 5})
	check(visits.make_offer(trader, "Ann", game.world) == null, "no plenty of anything")
	game.give({&"grain": 300})
	visits.here = [visits.make_offer(trader, "Ann", game.world)]
	check_equal(visits.here[0].wants, game.data.amounts({&"grain": 100}), "a fifth of the stock")
	check_equal(visits.here[0].gives.keys(), [game.data.resource(&"ore")], "what is short")


func test_they_buy_what_outposts_gather_but_never_bring_it() -> void:
	var camp := OutpostDef.new()
	camp.id = &"camp"
	camp.gathers = game.data.resource(&"ore")
	game.data.catalog.add(camp)
	var trader := _add(Kind.TRADER)
	var seller := _add(Kind.SELLER)
	_start()
	game.give({&"grain": 500, &"wood": 90, &"ore": 5, &"bar": 1})
	check(visits.make_offer(seller, "Ann", game.world) == null, "no ore, nor what it makes")
	var visit := visits.make_offer(trader, "Ann", game.world)
	check_equal(visit.gives.keys(), [game.data.resource(&"wood")], "the least of the rest")
	game.settlement.storage.set_amount(&"ore", 1000)
	visit = visits.make_offer(trader, "Ann", game.world)
	check_equal(visit.wants.keys(), [game.data.resource(&"ore")], "but they take it")


func test_teachers_and_buyers() -> void:
	var teacher := _add(Kind.TEACHER)
	var buyer := _add(Kind.BUYER)
	_start()
	var lesson := visits.make_offer(teacher, "Ann", game.world)
	check_equal(lesson.gives, game.data.amounts({&"knowledge": 200}), "a fifth of the cap")
	check(visits.make_offer(buyer, "Ann", game.world) == null, "nothing to buy")
	game.give({&"ore": 500})
	var deal := visits.make_offer(buyer, "Ann", game.world)
	check_equal(deal.wants, game.data.amounts({&"ore": 100}), "takes ore")
	check_equal(deal.gives.keys(), [game.data.resource(&"grain")], "pays in food")


func test_guides_and_prospectors_show_the_nearest() -> void:
	game.data.catalog.rules.exploration.camp_sight = 3
	game.layout.ruins = {Vector2i(0, 5): true, Vector2i(0, 7): true}
	game.with_deposit(Vector2i(5, 0), &"ore").with_deposit(Vector2i(7, 0), &"ore")
	var guide := _add(Kind.GUIDE)
	var prospector := _add(Kind.PROSPECTOR)
	_start()
	game.settlement.map.explored_caves.clear()
	game.give({&"grain": 1000, &"wood": 1000, &"bar": 1000})
	visits.here = [visits.make_offer(guide, "Ann", game.world)]
	check_equal(visits.here[0].reveal_hex, Vector2i(0, 5), "the nearest ruins")
	check(visits.accept(visits.here[0], game.world), "accepted")
	check(game.settlement.map.revealed.has(Vector2i(0, 5)), "shown")
	visits.here = [visits.make_offer(prospector, "Ann", game.world)]
	check(visits.accept(visits.here[0], game.world), "accepted")
	check(game.settlement.map.explored_caves.has(Vector2i(5, 0)), "the nearest cave")
	check_equal(game.get_amount(&"knowledge"), 5.0, "teaches as usual")


func test_a_blessing_ends() -> void:
	var pilgrim := _add(Kind.BLESSING)
	pilgrim.amount = 0.5
	pilgrim.duration_minutes = 1.0
	_start()
	game.give({&"grain": 1000})
	visits.here = [visits.make_offer(pilgrim, "Ann", game.world)]
	visits.accept(visits.here[0], game.world)
	var farm := game.put(&"farm", Vector2i(1, 0))
	check_near(game.settlement.work_speed.get_skill(farm), 1.5, "blessed")
	check(visits.make_offer(pilgrim, "Ann", game.world) == null, "not twice")
	visits.tick(game.world, 61.0)
	check_near(game.settlement.work_speed.get_skill(farm), 1.0, "over")


func test_they_remember_how_they_were_treated() -> void:
	var wanderer := _add(Kind.WORKER)
	_start()
	game.give({&"grain": 1000})
	var usual := visits.get_price_factor(wanderer, "Ann")
	for i in 3:
		visits.here = [visits.make_offer(wanderer, "Ann", game.world)]
		visits.send_away(visits.here[0])
	check(visits.get_price_factor(wanderer, "Ann") > usual, "dearer")
	check(visits.make_visit(game.world) == null, "and doesn't come back")
	var loaded := TravellerVisits.new(game.world)
	loaded.load_save_data(visits.to_save_data(), game.data.catalog)
	check_equal(loaded.get_memory(wanderer, "Ann").goodwill, -3, "even after loading")


func _start() -> void:
	visits = game.start().world.visits


func _add(kind: TravellerDef.Kind) -> TravellerDef:
	var def := TravellerDef.new()
	def.id = "traveller%d" % kind
	def.kind = kind
	def.names = ["Ann"]
	game.data.catalog.add(def)
	return def
