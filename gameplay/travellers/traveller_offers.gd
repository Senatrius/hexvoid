class_name TravellerOffers extends RefCounted
## Works out what each kind of traveller offers a settlement at this moment. A
## kind without an offer that makes sense now gives null.

## Traders only come when some stock is at least this full.
const PLENTY := 0.3

var _rules: TravellerRules
var _values: TradeValues
var _resources: Array[ResourceDef] = []
## Travellers buy these but never bring them, or nobody would need an outpost.
var _distant_goods: Dictionary[ResourceDef, bool] = {}
var _rng: RandomNumberGenerator


func _init(catalog: Catalog, rng: RandomNumberGenerator) -> void:
	_rules = catalog.rules.travellers
	_values = TradeValues.new(catalog.recipes.values())
	_resources = catalog.resources.values()
	_distant_goods = _find_distant_goods(catalog)
	_rng = rng


## [param price] is what this person asks, compared to the usual: below 1.0 is
## better for the player.
func make(definition: TravellerDef, price: float, world: World) -> Visit:
	var visit := Visit.new()
	visit.definition = definition
	visit.seconds_left = _rules.stay_minutes * 60.0
	var settlement := world.current
	var is_offer := false
	# Those who pay give more for a better price, instead of asking for less.
	var payout := definition.price_factor * definition.price_factor / price
	match definition.kind:
		TravellerDef.Kind.WORKER:
			is_offer = _offer_work(visit, price, settlement)
		TravellerDef.Kind.SELLER:
			is_offer = _sell(visit, price, settlement.storage)
		TravellerDef.Kind.TRADER:
			is_offer = _trade(visit, payout, settlement.storage)
		TravellerDef.Kind.GUIDE:
			is_offer = _guide(visit, price, world)
		TravellerDef.Kind.TEACHER:
			is_offer = _teach(visit, price, settlement.storage)
		TravellerDef.Kind.BUYER:
			is_offer = _buy(visit, payout, settlement.storage)
		TravellerDef.Kind.BLESSING:
			is_offer = _bless(visit, price, world)
		TravellerDef.Kind.PROSPECTOR:
			is_offer = _prospect(visit, price, world)
	return visit if is_offer else null


## What the settlement has had before. Knowledge is left out: it can't be traded.
func get_known_goods(storage: CampStorage) -> Array[ResourceDef]:
	return _resources.filter(func(resource: ResourceDef) -> bool:
		return resource != _rules.knowledge and storage.known.has(resource.id))


func _offer_work(visit: Visit, price: float, settlement: Settlement) -> bool:
	visit.joins_as_worker = true
	visit.wants = Amounts.rounded_up(Amounts.times(settlement.workforce.get_cost(), price))
	return settlement.workforce.has_room()


func _sell(visit: Visit, price: float, storage: CampStorage) -> bool:
	var goods := _get_wares(storage).filter(func(resource: ResourceDef) -> bool:
		return storage.get_room(resource) >= 1.0 and not _distant_goods.has(resource))
	return not goods.is_empty() and _offer_for_currency(visit, _pick(goods), price, storage)


func _teach(visit: Visit, price: float, storage: CampStorage) -> bool:
	return storage.get_room(_rules.knowledge) >= 1.0 \
			and _offer_for_currency(visit, _rules.knowledge, price, storage)


func _offer_for_currency(visit: Visit, resource: ResourceDef, price: float,
		storage: CampStorage) -> bool:
	var worth := _values.get_value(resource) * price
	# Never more than half of what the camp can hold to pay with.
	var affordable := floorf(storage.get_capacity(_rules.currency) * 0.5 / worth)
	var amount := floorf(minf(minf(_get_share_of_capacity(visit, resource, storage),
			storage.get_room(resource)), maxf(affordable, 1.0)))
	visit.gives = {resource: amount}
	visit.wants = {_rules.currency: ceilf(amount * worth)}
	return amount >= 1.0


func _trade(visit: Visit, payout: float, storage: CampStorage) -> bool:
	var goods := get_known_goods(storage)
	goods.sort_custom(func(a: ResourceDef, b: ResourceDef) -> bool:
		return _get_fill(a, storage) > _get_fill(b, storage))
	var brought := goods.filter(func(resource: ResourceDef) -> bool:
		return not _distant_goods.has(resource))
	if brought.is_empty() or goods.front() == brought.back() \
			or _get_fill(goods.front(), storage) < PLENTY:
		return false
	return _offer_for_goods(visit, goods.front(), brought.back(), payout, storage)


func _buy(visit: Visit, payout: float, storage: CampStorage) -> bool:
	var goods := _get_wares(storage).filter(func(resource: ResourceDef) -> bool:
		return _get_fill(resource, storage) >= PLENTY)
	return not goods.is_empty() \
			and _offer_for_goods(visit, _pick(goods), _rules.currency, payout, storage)


func _offer_for_goods(visit: Visit, taken: ResourceDef, given: ResourceDef, payout: float,
		storage: CampStorage) -> bool:
	var amount := maxf(floorf(storage.get_amount(taken.id) * visit.definition.amount_share), 1.0)
	var paid := floorf(minf(amount * _values.get_value(taken) * payout / _values.get_value(given),
			storage.get_room(given)))
	visit.wants = {taken: amount}
	visit.gives = {given: paid}
	return paid >= 1.0


func _guide(visit: Visit, price: float, world: World) -> bool:
	var map := world.current.map
	var hidden: Array[Vector2i] = (map.ruins.keys() + map.landmarks.keys()).filter(
			func(hex: Vector2i) -> bool: return not map.revealed.has(hex))
	visit.reveal_hex = _get_nearest(hidden, world.current.buildings.center)
	_ask_for_shares(visit, [_rules.currency, _rules.guide_wants], price, world.current.storage)
	return visit.reveal_hex != RegionMap.NOWHERE


func _bless(visit: Visit, price: float, world: World) -> bool:
	visit.blessing = visit.definition.amount
	visit.blessing_seconds = visit.definition.duration_minutes * 60.0
	_ask_for_shares(visit, [_rules.currency], price, world.current.storage)
	return not world.visits.blessing.is_active()


func _prospect(visit: Visit, price: float, world: World) -> bool:
	var unexplored: Array[Vector2i] = world.current.map.deposits.keys().filter(
			func(hex: Vector2i) -> bool: return not world.current.map.explored_caves.has(hex))
	visit.cave_hex = _get_nearest(unexplored, world.current.buildings.center)
	_ask_for_shares(visit, [_rules.currency, _rules.prospector_wants], price,
			world.current.storage)
	return visit.cave_hex != RegionMap.NOWHERE


func _ask_for_shares(visit: Visit, resources: Array[ResourceDef], price: float,
		storage: CampStorage) -> void:
	for resource in resources:
		visit.wants[resource] = ceilf(_get_share_of_capacity(visit, resource, storage) * price)


func _get_share_of_capacity(visit: Visit, resource: ResourceDef, storage: CampStorage) -> float:
	return maxf(floorf(storage.get_capacity(resource) * visit.definition.amount_share), 1.0)


# What sellers carry and buyers look for: everything but the basics.
func _get_wares(storage: CampStorage) -> Array[ResourceDef]:
	return get_known_goods(storage).filter(func(resource: ResourceDef) -> bool:
		return resource != _rules.currency and resource != _rules.guide_wants)


func _get_fill(resource: ResourceDef, storage: CampStorage) -> float:
	return storage.get_amount(resource.id) / maxf(storage.get_capacity(resource), 1.0)


func _pick(goods: Array[ResourceDef]) -> ResourceDef:
	return goods[_rng.randi_range(0, goods.size() - 1)]


## What outposts gather, and everything that takes some of it to make.
static func _find_distant_goods(catalog: Catalog) -> Dictionary[ResourceDef, bool]:
	var distant: Dictionary[ResourceDef, bool] = {}
	for outpost: OutpostDef in catalog.outposts.values():
		distant[outpost.gathers] = true
	var count := -1
	while count != distant.size():
		count = distant.size()
		for recipe: RecipeDef in catalog.recipes.values():
			if recipe.input.keys().any(func(part: ResourceDef) -> bool:
				return distant.has(part)):
				for product in recipe.output:
					distant[product] = true
	return distant


static func _get_nearest(hexes: Array[Vector2i], center: Vector2i) -> Vector2i:
	var nearest := RegionMap.NOWHERE
	for hex in hexes:
		if nearest == RegionMap.NOWHERE \
				or HexMath.distance(hex, center) < HexMath.distance(nearest, center):
			nearest = hex
	return nearest
