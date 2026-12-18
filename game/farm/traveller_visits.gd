class_name TravellerVisits
extends RefCounted
## Travellers who come by while the game is played, one at a time, each with
## one offer that the player takes or leaves. They never come while the game is
## closed, so they are a reward for watching, never something that is missed.
##
## Holds no reference to the settlement; it is passed in, so the two don't keep
## each other alive.

## A traveller at the camp now.
class Visit:
	var definition: TravellerDefinition
	var seconds_left := 0.0
	## What the traveller asks for, by ingredient.
	var wants := {}
	## What the traveller gives, by ingredient.
	var gives := {}
	var joins_as_worker := false
	## For a guide: the hidden hex shown, or FarmSim.NO_TARGET.
	var reveal_hex := FarmSim.NO_TARGET

## How far around a guide's hex is shown.
const GUIDE_SIGHT := 2

var current: Visit
var seconds_to_next := 0.0
var rng := RandomNumberGenerator.new()


func _init(balance: FarmBalance) -> void:
	rng.randomize()
	seconds_to_next = balance.traveller_first_minutes * 60.0


## True when a traveller came or left.
func tick(sim: FarmSim, delta: float) -> bool:
	if current != null:
		current.seconds_left -= delta
		if current.seconds_left <= 0.0:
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


## A visit from a kind picked by weight among those that have an offer now, or
## null if none has.
func make_visit(sim: FarmSim) -> Visit:
	var visits: Array[Visit] = []
	var weights := PackedFloat32Array()
	for definition in sim.balance.travellers:
		var visit := make_offer(sim, definition)
		if visit != null and definition.weight > 0.0:
			visits.append(visit)
			weights.append(definition.weight)
	if visits.is_empty():
		return null
	return visits[rng.rand_weighted(weights)]


## The offer this kind of traveller would make now, or null if it has none.
func make_offer(sim: FarmSim, definition: TravellerDefinition) -> Visit:
	var visit := Visit.new()
	visit.definition = definition
	visit.seconds_left = sim.balance.traveller_stay_minutes * 60.0
	match definition.kind:
		TravellerDefinition.Kind.WORKER:
			if sim.worker_count >= sim.get_housing():
				return null
			visit.joins_as_worker = true
			visit.wants = {&"food": maxi(ceili(sim.get_worker_cost() * definition.price_factor), 1)}
		TravellerDefinition.Kind.SELLER:
			var goods := get_known_goods(sim).filter(func(ingredient: Variant) -> bool:
				return not (ingredient is StringName) and sim.get_room(ingredient) > 0)
			if goods.is_empty():
				return null
			var ingredient: Variant = goods[rng.randi_range(0, goods.size() - 1)]
			var worth := get_value(sim, ingredient) * definition.price_factor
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
					* definition.price_factor / get_value(sim, given)), sim.get_room(given))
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
						* definition.amount_share * definition.price_factor), 1)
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
	_leave(sim)
	return true


func send_away(sim: FarmSim) -> void:
	if current != null:
		_leave(sim)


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
	current = null
	seconds_to_next = rng.randf_range(sim.balance.traveller_min_minutes,
			sim.balance.traveller_max_minutes) * 60.0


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
