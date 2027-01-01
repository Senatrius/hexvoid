class_name TravellerVisits extends RefCounted
## Travellers who come to the market while the game is played, one for each stall,
## each with one offer that the player takes or leaves. Nobody new comes while the
## game is closed, but guests of an inn wait there for the player.
##
## Every visitor is a named person who remembers how they were treated: taking
## their offer raises their goodwill, which makes their prices better; sending
## them away lowers it, and someone who was turned away often stops coming.
##
## The world is passed in and never kept, so the two don't keep each other alive.

## What the settlement means to one traveller.
class Memory:
	var visits := 0
	var goodwill := 0

## How far around a guide's hex is shown.
const GUIDE_SIGHT := 5
## Each point of goodwill makes prices this share better, or worse below zero.
const GOODWILL_PRICE_STEP := 0.06
const MAX_GOODWILL := 5
## Someone with this little goodwill doesn't come back.
const UNWELCOME_GOODWILL := -3
## How long to wait when nobody has anything to offer.
const RETRY_SECONDS := 60.0
## How soon someone comes at the earliest after the game was closed.
const ARRIVAL_SECONDS := 10.0

## The travellers at any market now.
var here: Array[Visit] = []
var seconds_to_next := 0.0
var rng := RandomNumberGenerator.new()
var blessing: Blessing
## By "kind id/name".
var memories: Dictionary[String, Memory] = {}

var _definitions: Array[TravellerDef] = []
var _rules: TravellerRules
var _offers: TravellerOffers
var _modifiers: Modifiers


func _init(world: World) -> void:
	rng.randomize()
	_definitions = world.catalog.travellers.values()
	_rules = world.catalog.rules.travellers
	_offers = TravellerOffers.new(world.catalog, rng)
	_modifiers = world.modifiers
	blessing = Blessing.new(world.bonuses)
	seconds_to_next = _rules.first_minutes * 60.0


## Those at the market of one settlement.
func get_visits_in(region: Vector2i) -> Array[Visit]:
	return here.filter(func(visit: Visit) -> bool: return visit.region == region)


## Newcomers go where the player is; whoever is already somewhere stays there.
func tick(world: World, delta: float) -> void:
	blessing.tick(delta)
	for visit: Visit in here.duplicate():
		visit.seconds_left -= delta
		if visit.seconds_left <= 0.0 or _is_pointless(visit, world.get_settlement(visit.region).map):
			_leave(visit)
	if world.current == null \
			or get_visits_in(world.current.region).size() >= get_stall_count(world):
		return
	seconds_to_next -= delta
	if seconds_to_next <= 0.0:
		var visit := make_visit(world)
		if visit == null:
			seconds_to_next = RETRY_SECONDS
		else:
			here.append(visit)
			seconds_to_next = _pick_seconds_between(world.current)


## How many can stay in the current settlement at the same time: at markets and inns, and
## at a wonder made for it.
static func get_stall_count(world: World) -> int:
	var count := 0
	for building in world.current.buildings.get_all():
		if building.definition.stalls > 0:
			count += building.definition.stalls + roundi(world.current.modifiers.get_sum(
					ModifierDef.Stat.STALLS, building.definition, building.position))
	for site in world.projects.get_sites_in(world.current.region):
		if has_stalls(site):
			count += (site.definition as WonderDef).stalls
	return count


## Whether a great project is one where travellers stay.
static func has_stalls(site: ProjectSite) -> bool:
	return site.is_finished() and site.definition is WonderDef and site.definition.stalls > 0


static func has_inn(settlement: Settlement) -> bool:
	return settlement.buildings.get_homes().any(func(home: BuildingInstance) -> bool:
		return home.definition.housing.accept_travellers)


## A visit from a kind picked by weight among those that have an offer now and
## someone still willing to come, or null if none has.
func make_visit(world: World) -> Visit:
	var visits: Array[Visit] = []
	var weights := PackedFloat32Array()
	for definition in _definitions:
		# One of a kind at a time, or two could offer the very same thing.
		if here.any(func(visit: Visit) -> bool: return visit.definition == definition):
			continue
		var people := _get_willing_people(definition)
		if people.is_empty() or definition.weight <= 0.0:
			continue
		var visit := make_offer(definition, people[rng.randi_range(0, people.size() - 1)], world)
		if visit != null:
			visits.append(visit)
			weights.append(definition.weight)
	return null if visits.is_empty() else visits[rng.rand_weighted(weights)]


## What [param person] would offer now, or null.
func make_offer(definition: TravellerDef, person: String, world: World) -> Visit:
	var visit := _offers.make(definition, get_price_factor(definition, person), world)
	if visit != null:
		visit.person = person
		visit.region = world.current.region
		if has_inn(world.current):
			visit.seconds_left *= _rules.inn_stay_factor
	return visit


# --- Memory ---

static func get_key(definition: TravellerDef, person: String) -> String:
	return "%s/%s" % [definition.id, person]


## A stranger remembers nothing.
func get_memory(definition: TravellerDef, person: String) -> Memory:
	return memories.get(get_key(definition, person), Memory.new())


## How a person's prices compare to the usual: better with goodwill, and a little
## different for everyone, so some haggle harder than others.
func get_price_factor(definition: TravellerDef, person: String) -> float:
	var goodwill := get_memory(definition, person).goodwill
	var temper := 0.9 + 0.2 * float(abs(hash(get_key(definition, person))) % 1000) / 999.0
	return definition.price_factor * temper * (1.0 - goodwill * GOODWILL_PRICE_STEP) \
			* _modifiers.get_factor(ModifierDef.Stat.TRADE_PRICE)


# --- Answering ---

func can_accept(visit: Visit, settlement: Settlement) -> bool:
	return here.has(visit) and visit.region == settlement.region \
			and settlement.storage.can_pay(visit.wants) \
			and (not visit.joins_as_worker or settlement.workforce.has_room())


func accept(visit: Visit, world: World) -> bool:
	var settlement := world.current
	if not can_accept(visit, settlement):
		return false
	settlement.storage.pay(visit.wants)
	settlement.storage.store_all(visit.gives)
	if visit.joins_as_worker:
		settlement.workforce.join()
	if visit.reveal_hex != RegionMap.NOWHERE:
		world.current.map.reveal_around(visit.reveal_hex, GUIDE_SIGHT)
	if visit.cave_hex != RegionMap.NOWHERE:
		world.current.map.reveal_around(visit.cave_hex, 1)
		world.current.exploration.explore_cave_for_free(visit.cave_hex, settlement.storage)
	if visit.blessing > 0.0:
		blessing.start(visit.blessing, visit.blessing_seconds)
	_change_goodwill(visit, 1)
	_leave(visit)
	return true


func send_away(visit: Visit) -> void:
	if here.has(visit):
		_change_goodwill(visit, -1)
		_leave(visit)


## For time away: travellers go on unless there is an inn, a blessing ends, and
## after a longer time the next one arrives soon.
func pass_time(world: World, seconds: float) -> void:
	blessing.end()
	for visit: Visit in here.duplicate():
		if not has_inn(world.get_settlement(visit.region)):
			_leave(visit)
	seconds_to_next = maxf(seconds_to_next - seconds, minf(seconds_to_next, ARRIVAL_SECONDS))


func to_save_data() -> Dictionary:
	var remembered := {}
	for key in memories:
		remembered[key] = {"visits": memories[key].visits, "goodwill": memories[key].goodwill}
	return {"memories": remembered, "seconds_to_next": seconds_to_next,
			"here": here.map(func(visit: Visit) -> Dictionary: return visit.to_save_data())}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	# Older saves only hold the memories.
	var remembered: Dictionary = data.get("memories", data)
	for key: String in remembered:
		var memory := Memory.new()
		memory.visits = int(remembered[key].visits)
		memory.goodwill = int(remembered[key].goodwill)
		memories[key] = memory
	seconds_to_next = data.get("seconds_to_next", seconds_to_next)
	for saved: Dictionary in data.get("here", []):
		var visit := Visit.from_save_data(saved, catalog)
		if visit != null:
			here.append(visit)


func _get_willing_people(definition: TravellerDef) -> Array[String]:
	var people: Array[String] = []
	for person in definition.names:
		if get_memory(definition, person).goodwill > UNWELCOME_GOODWILL:
			people.append(person)
	return people


# The player found meanwhile what a guide or prospector would have shown.
func _is_pointless(visit: Visit, map: RegionMap) -> bool:
	return map.revealed.has(visit.reveal_hex) or map.explored_caves.has(visit.cave_hex)


func _remember(visit: Visit) -> Memory:
	return memories.get_or_add(get_key(visit.definition, visit.person), Memory.new())


func _change_goodwill(visit: Visit, change: int) -> void:
	var memory := _remember(visit)
	memory.goodwill = clampi(memory.goodwill + change, UNWELCOME_GOODWILL, MAX_GOODWILL)


# A visit that was never answered counts as one too, but changes nothing else.
func _leave(visit: Visit) -> void:
	_remember(visit).visits += 1
	here.erase(visit)


func _pick_seconds_between(settlement: Settlement) -> float:
	var seconds := rng.randf_range(_rules.min_minutes, _rules.max_minutes) * 60.0
	return seconds / _rules.inn_visits_factor if has_inn(settlement) else seconds
