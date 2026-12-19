class_name TravellerVisits
extends RefCounted
## Travellers who come by while the game is played, one at a time, each with
## one offer that the player takes or leaves. They never come while the game is
## closed, so they are a reward for watching, never something that is missed.
##
## Every visitor is a named person who remembers how they were treated: taking
## their offer raises their goodwill, which makes their prices better; sending
## them away lowers it, and someone who was turned away often stops coming.
##
## Holds no reference to the settlement; it is passed in, so the two don't keep
## each other alive.

## A traveller at the camp now.
class Visit:
	var definition: TravellerDefinition
	var person := ""
	var seconds_left := 0.0
	## What the traveller asks for, by ingredient.
	var wants := {}
	## What the traveller gives, by ingredient.
	var gives := {}
	var joins_as_worker := false
	## For a guide: the hidden hex shown, or FarmSim.NO_TARGET.
	var reveal_hex := FarmSim.NO_TARGET
	## For a prospector: the cave explored, or FarmSim.NO_TARGET.
	var cave_hex := FarmSim.NO_TARGET
	## For a blessing: how much faster workers work, and for how long.
	var blessing := 0.0
	var blessing_seconds := 0.0


## What the settlement means to one traveller.
class Memory:
	var visits := 0
	var goodwill := 0

## How far around a guide's hex is shown.
const GUIDE_SIGHT := 2
## Each point of goodwill makes prices this share better, or worse below zero.
const GOODWILL_PRICE_STEP := 0.06
const MAX_GOODWILL := 5
## Someone with this little goodwill doesn't come back.
const UNWELCOME_GOODWILL := -3

var current: Visit
var seconds_to_next := 0.0
var rng := RandomNumberGenerator.new()
## By "kind id/name". Saved, unlike the visit itself.
var memories: Dictionary[String, Memory] = {}


func _init(balance: FarmBalance) -> void:
	rng.randomize()
	seconds_to_next = balance.traveller_first_minutes * 60.0


## True when a traveller came or left.
func tick(sim: FarmSim, delta: float) -> bool:
	if current != null:
		current.seconds_left -= delta
		if current.seconds_left <= 0.0:
			_remember(0)
			_leave(sim)
			return true
		return false
	# Only once the opening is over.
	if sim.lumber_camps.is_empty() or sim.balance.travellers.is_empty():
		return false
	seconds_to_next -= delta
	if seconds_to_next > 0.0:
		return false
	current = make_visit(sim)
	if current == null:
		# Nobody has anything to offer now; look again in a minute.
		seconds_to_next = 60.0
		return false
	return true


## A visit from a kind picked by weight among those that have an offer now and
## someone still willing to come, or null if none has.
func make_visit(sim: FarmSim) -> Visit:
	var visits: Array[Visit] = []
	var weights := PackedFloat32Array()
	for definition in sim.balance.travellers:
		var people := Array(definition.names).filter(func(person: String) -> bool:
			return get_memory(definition, person).goodwill > UNWELCOME_GOODWILL)
		if definition.names.is_empty():
			people = [definition.display_name]
		if people.is_empty() or definition.weight <= 0.0:
			continue
		var visit := make_offer(sim, definition, people[rng.randi_range(0, people.size() - 1)])
		if visit != null:
			visits.append(visit)
			weights.append(definition.weight)
	if visits.is_empty():
		return null
	return visits[rng.rand_weighted(weights)]


static func get_key(definition: TravellerDefinition, person: String) -> String:
	return "%s/%s" % [definition.id, person]


## What [param person] remembers; a stranger remembers nothing.
func get_memory(definition: TravellerDefinition, person: String) -> Memory:
	return memories.get(get_key(definition, person), Memory.new())


## How a person's prices compare to the kind's: better with goodwill, and a
## little different for everyone, so some haggle harder than others.
func get_price_factor(definition: TravellerDefinition, person: String) -> float:
	var goodwill := get_memory(definition, person).goodwill
	var temper := 0.9 + 0.2 * float(abs(hash(get_key(definition, person))) % 1000) / 999.0
	return definition.price_factor * temper * (1.0 - goodwill * GOODWILL_PRICE_STEP)


## The offer [param person] of this kind would make now, or null if they have
## none. Without a person, one of the kind's people is picked. For a buyer or trader a better price means more given; for the rest,
## less asked.
func make_offer(sim: FarmSim, definition: TravellerDefinition, person := "") -> Visit:
	var visit := Visit.new()
	visit.definition = definition
	if person.is_empty():
		person = definition.display_name if definition.names.is_empty() \
				else definition.names[rng.randi_range(0, definition.names.size() - 1)]
	visit.person = person
	visit.seconds_left = sim.balance.traveller_stay_minutes * 60.0
	var price := get_price_factor(definition, visit.person)
	# Traders and buyers pay out: goodwill makes them give more, not ask less.
	var payout := definition.price_factor * definition.price_factor / price
	match definition.kind:
		TravellerDefinition.Kind.WORKER:
			if sim.worker_count >= sim.get_housing():
				return null
			visit.joins_as_worker = true
			visit.wants = {&"food": maxi(ceili(sim.get_worker_cost() * price), 1)}
		TravellerDefinition.Kind.SELLER:
			var goods := get_known_goods(sim).filter(func(ingredient: Variant) -> bool:
				return not (ingredient is StringName) and sim.get_room(ingredient) > 0)
			if goods.is_empty():
				return null
			var ingredient: Variant = goods[rng.randi_range(0, goods.size() - 1)]
			var worth := get_value(sim, ingredient) * price
			# Never more than half the food the camp can hold.
			var amount := mini(maxi(floori(sim.get_storage(ingredient) * definition.amount_share), 1),
					sim.get_room(ingredient))
			amount = mini(amount, maxi(floori(sim.get_storage(&"food") * 0.5 / worth), 1))
			visit.gives = {ingredient: amount}
			visit.wants = {&"food": maxi(ceili(amount * worth), 1)}
		TravellerDefinition.Kind.TRADER:
			var goods := get_known_goods(sim)
			var fill := func(ingredient: Variant) -> float:
				return float(sim.get_stock(ingredient)) / sim.get_storage(ingredient)
			goods.sort_custom(func(a: Variant, b: Variant) -> bool: return fill.call(a) > fill.call(b))
			if goods.size() < 2 or fill.call(goods[0]) < 0.3:
				return null
			var taken: Variant = goods[0]
			var given: Variant = goods[goods.size() - 1]
			var amount := maxi(floori(sim.get_stock(taken) * definition.amount_share), 1)
			var given_amount := mini(floori(amount * get_value(sim, taken)
					* payout / get_value(sim, given)), sim.get_room(given))
			if given_amount < 1:
				return null
			visit.wants = {taken: amount}
			visit.gives = {given: given_amount}
		TravellerDefinition.Kind.GUIDE:
			visit.reveal_hex = _find_hidden_find(sim)
			if visit.reveal_hex == FarmSim.NO_TARGET:
				return null
			for ingredient: StringName in [&"food", &"wood"]:
				visit.wants[ingredient] = maxi(ceili(sim.get_storage(ingredient)
						* definition.amount_share * price), 1)
		TravellerDefinition.Kind.TEACHER:
			var knowledge := sim.balance.knowledge_source
			if knowledge == null or sim.get_room(knowledge) <= 0:
				return null
			var amount := mini(maxi(floori(sim.get_storage(knowledge) * definition.amount_share), 1),
					sim.get_room(knowledge))
			visit.gives = {knowledge: amount}
			visit.wants = {&"food": maxi(ceili(amount * get_value(sim, knowledge) * price), 1)}
		TravellerDefinition.Kind.BUYER:
			var goods := get_known_goods(sim).filter(func(ingredient: Variant) -> bool:
				return not (ingredient is StringName) \
						and sim.get_stock(ingredient) >= sim.get_storage(ingredient) * 0.3)
			if goods.is_empty() or sim.get_room(&"food") <= 0:
				return null
			var taken: Variant = goods[rng.randi_range(0, goods.size() - 1)]
			var amount := maxi(floori(sim.get_stock(taken) * definition.amount_share), 1)
			var paid := mini(floori(amount * get_value(sim, taken) * payout), sim.get_room(&"food"))
			if paid < 1:
				return null
			visit.wants = {taken: amount}
			visit.gives = {&"food": paid}
		TravellerDefinition.Kind.BLESSING:
			if sim.blessing_seconds_left > 0.0:
				return null
			visit.blessing = definition.amount
			visit.blessing_seconds = definition.duration_minutes * 60.0
			visit.wants = {&"food": maxi(ceili(sim.get_storage(&"food")
					* definition.amount_share * price), 1)}
		TravellerDefinition.Kind.PROSPECTOR:
			visit.cave_hex = _find_unexplored_cave(sim)
			if visit.cave_hex == FarmSim.NO_TARGET:
				return null
			visit.wants = {&"food": maxi(ceili(sim.get_storage(&"food")
					* definition.amount_share * price), 1)}
			var tools := sim.balance.find_craft_building(&"workshop")
			if tools != null:
				visit.wants[tools] = maxi(ceili(sim.get_storage(tools)
						* definition.amount_share * price), 1)
	return visit


func can_accept(sim: FarmSim) -> bool:
	if current == null:
		return false
	if current.joins_as_worker and sim.worker_count >= sim.get_housing():
		return false
	return current.wants.keys().all(func(ingredient: Variant) -> bool:
		return sim.get_stock(ingredient) >= current.wants[ingredient])


func accept(sim: FarmSim) -> bool:
	if not can_accept(sim):
		return false
	for ingredient: Variant in current.wants:
		sim.set_stock(ingredient, sim.get_stock(ingredient) - current.wants[ingredient])
	for ingredient: Variant in current.gives:
		sim.add_to_stock(ingredient, current.gives[ingredient])
	if current.joins_as_worker:
		sim.worker_count += 1
	if current.reveal_hex != FarmSim.NO_TARGET:
		sim.reveal_around(current.reveal_hex, GUIDE_SIGHT)
	if current.cave_hex != FarmSim.NO_TARGET:
		sim.reveal_around(current.cave_hex, 1)
		sim.explore_cave_for_free(current.cave_hex)
	if current.blessing > 0.0:
		sim.bless(current.blessing, current.blessing_seconds)
	_remember(1)
	_leave(sim)
	return true


func send_away(sim: FarmSim) -> void:
	if current != null:
		_remember(-1)
		_leave(sim)


## For time away: the traveller just goes on, with nothing remembered.
func leave_quietly(sim: FarmSim) -> void:
	if current != null:
		_leave(sim)


func to_save_data() -> Dictionary:
	var data := {}
	for key in memories:
		data[key] = {"visits": memories[key].visits, "goodwill": memories[key].goodwill}
	return data


func load_save_data(data: Dictionary) -> void:
	for key: String in data:
		var memory := Memory.new()
		memory.visits = data[key].get("visits", 0)
		memory.goodwill = data[key].get("goodwill", 0)
		memories[key] = memory


# A visit counts once it is answered, either way. Leaving unanswered counts as
# a visit too, but changes nothing else.
func _remember(goodwill_change: int) -> void:
	var memory: Memory = memories.get_or_add(get_key(current.definition, current.person),
			Memory.new())
	memory.goodwill = clampi(memory.goodwill + goodwill_change, UNWELCOME_GOODWILL, MAX_GOODWILL)


## Food, wood, and the minerals and products the settlement has found or makes.
## Knowledge is left out: it can't be bought.
func get_known_goods(sim: FarmSim) -> Array:
	var goods: Array = [&"food", &"wood"]
	for mineral in sim.balance.minerals:
		if sim.is_mineral_discovered(mineral):
			goods.append(mineral)
	for definition in sim.balance.craft_buildings:
		if definition == sim.balance.knowledge_source:
			continue
		if sim.get_product_count(definition) > 0 or sim.craft_buildings.values().any(
				func(building: FarmSim.CraftBuilding) -> bool:
					return building.definition == definition):
			goods.append(definition)
	return goods


## What one unit is worth in food: wood 3, a mineral as set in the balance, a
## product what goes into it plus as much again for the work.
func get_value(sim: FarmSim, ingredient: Variant) -> float:
	if ingredient is MineralDefinition:
		return sim.balance.mineral_trade_value
	if ingredient is CraftBuildingDefinition:
		var worth := 0.0
		var ingredients := sim.get_ingredients(ingredient)
		for part: Variant in ingredients:
			worth += ingredients[part] * get_value(sim, part)
		return maxf(worth * 2.0, 1.0)
	return 3.0 if ingredient == &"wood" else 1.0


func _leave(sim: FarmSim) -> void:
	if current != null:
		memories.get_or_add(get_key(current.definition, current.person), Memory.new()).visits += 1
	current = null
	seconds_to_next = rng.randf_range(sim.balance.traveller_min_minutes,
			sim.balance.traveller_max_minutes) * 60.0


# The cave nearest the camp that nobody has explored.
func _find_unexplored_cave(sim: FarmSim) -> Vector2i:
	var best := FarmSim.NO_TARGET
	for hex in sim.get_cave_hexes():
		if sim.explored_caves.has(hex):
			continue
		if best == FarmSim.NO_TARGET or HexMath.distance(hex, sim.settlement_hex) \
				< HexMath.distance(best, sim.settlement_hex):
			best = hex
	return best


# The hidden ruin or landmark nearest the camp.
func _find_hidden_find(sim: FarmSim) -> Vector2i:
	var best := FarmSim.NO_TARGET
	for hex: Vector2i in sim.ruins.keys() + sim.landmarks.keys():
		if sim.revealed.has(hex):
			continue
		if best == FarmSim.NO_TARGET or HexMath.distance(hex, sim.settlement_hex) \
				< HexMath.distance(best, sim.settlement_hex):
			best = hex
	return best
