extends TestCase

const Kind := TravellerDef.Kind

var game := TestWorld.new()
var visits: TravellerVisits


func test_they_come_after_the_opening_and_leave_again() -> void:
	_add(Kind.WORKER)
	_start()
	visits.tick(game.world, 1000.0)
	check(visits.current == null, "too early")
	game.put(&"camp", Vector2i(1, 0))
	visits.tick(game.world, 1000.0)
	check(visits.current != null, "someone comes")
	visits.tick(game.world, 1000.0)
	check(visits.current == null, "and leaves")
	check_equal(visits.memories.values()[0].visits, 1, "remembers the visit")
	check_equal(visits.memories.values()[0].goodwill, 0, "without hard feelings")


func test_a_wanderer_joins_if_there_is_room() -> void:
	var wanderer := _add(Kind.WORKER)
	_start()
	game.give({&"grain": 100})
	visits.current = visits.make_offer(wanderer, "Ann", game.world)
	check(visits.accept(game.world), "accepted")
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
	visits.current = visits.make_offer(trader, "Ann", game.world)
	check_equal(visits.current.wants, game.data.amounts({&"grain": 100}), "a fifth of the stock")
	check_equal(visits.current.gives.keys(), [game.data.resource(&"ore")], "what is short")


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
	game.world.map.explored_caves.clear()
	game.give({&"grain": 1000, &"wood": 1000, &"bar": 1000})
	visits.current = visits.make_offer(guide, "Ann", game.world)
	check_equal(visits.current.reveal_hex, Vector2i(0, 5), "the nearest ruins")
	check(visits.accept(game.world), "accepted")
	check(game.world.map.revealed.has(Vector2i(0, 5)), "shown")
	visits.current = visits.make_offer(prospector, "Ann", game.world)
	check(visits.accept(game.world), "accepted")
	check(game.world.map.explored_caves.has(Vector2i(5, 0)), "the nearest cave")
	check_equal(game.get_amount(&"knowledge"), 5.0, "teaches as usual")


func test_a_blessing_ends() -> void:
	var pilgrim := _add(Kind.BLESSING)
	pilgrim.amount = 0.5
	pilgrim.duration_minutes = 1.0
	_start()
	game.give({&"grain": 1000})
	visits.current = visits.make_offer(pilgrim, "Ann", game.world)
	visits.accept(game.world)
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
		visits.current = visits.make_offer(wanderer, "Ann", game.world)
		visits.send_away()
	check(visits.get_price_factor(wanderer, "Ann") > usual, "dearer")
	check(visits.make_visit(game.world) == null, "and doesn't come back")
	var loaded := TravellerVisits.new(game.world)
	loaded.load_save_data(visits.to_save_data())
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
