class_name TravellerVisits extends RefCounted
## Travellers who come by while the game is played, one at a time, each with one
## offer that the player takes or leaves. They never come while the game is closed,
## so they are a reward for watching, never something that is missed.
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
const GUIDE_SIGHT := 2
## Each point of goodwill makes prices this share better, or worse below zero.
const GOODWILL_PRICE_STEP := 0.06
const MAX_GOODWILL := 5
## Someone with this little goodwill doesn't come back.
const UNWELCOME_GOODWILL := -3
## How long to wait when nobody has anything to offer.
const RETRY_SECONDS := 60.0

## The traveller at the camp now, or null. Not saved: they leave when the game
## closes.
var current: Visit
var seconds_to_next := 0.0
var rng := RandomNumberGenerator.new()
var blessing: Blessing
## By "kind id/name".
var memories: Dictionary[String, Memory] = {}

var _definitions: Array[TravellerDef] = []
var _rules: TravellerRules
var _offers: TravellerOffers


func _init(world: World) -> void:
	rng.randomize()
	_definitions = world.catalog.travellers.values()
	_rules = world.catalog.rules.travellers
	_offers = TravellerOffers.new(world.catalog, rng)
	blessing = Blessing.new(world.modifiers)
	seconds_to_next = _rules.first_minutes * 60.0


func tick(world: World, delta: float) -> void:
	blessing.tick(delta)
	if current != null:
		current.seconds_left -= delta
		if current.seconds_left <= 0.0:
			_leave()
		return
	# Only once the opening is over.
	if world.current == null or world.current.buildings.count(_rules.comes_after) == 0:
		return
	seconds_to_next -= delta
	if seconds_to_next <= 0.0:
		current = make_visit(world)
		if current == null:
			seconds_to_next = RETRY_SECONDS


## A visit from a kind picked by weight among those that have an offer now and
## someone still willing to come, or null if none has.
func make_visit(world: World) -> Visit:
	var visits: Array[Visit] = []
	var weights := PackedFloat32Array()
	for definition in _definitions:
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
	return definition.price_factor * temper * (1.0 - goodwill * GOODWILL_PRICE_STEP)


# --- Answering ---

func can_accept(settlement: Settlement) -> bool:
	return current != null and settlement.storage.can_pay(current.wants) \
			and (not current.joins_as_worker or settlement.workforce.has_room())


func accept(world: World) -> bool:
	var settlement := world.current
	if not can_accept(settlement):
		return false
	settlement.storage.pay(current.wants)
	settlement.storage.store_all(current.gives)
	if current.joins_as_worker:
		settlement.workforce.join()
	if current.reveal_hex != WorldMap.NOWHERE:
		world.map.reveal_around(current.reveal_hex, GUIDE_SIGHT)
	if current.cave_hex != WorldMap.NOWHERE:
		world.map.reveal_around(current.cave_hex, 1)
		world.exploration.explore_cave_for_free(current.cave_hex, settlement.storage)
	if current.blessing > 0.0:
		blessing.start(current.blessing, current.blessing_seconds)
	_change_goodwill(1)
	_leave()
	return true


func send_away() -> void:
	if current != null:
		_change_goodwill(-1)
		_leave()


## For time away: the traveller just goes on, and a blessing ends.
func end_all() -> void:
	blessing.end()
	if current != null:
		_leave()


func to_save_data() -> Dictionary:
	var data := {}
	for key in memories:
		data[key] = {"visits": memories[key].visits, "goodwill": memories[key].goodwill}
	return data


func load_save_data(data: Dictionary) -> void:
	for key: String in data:
		var memory := Memory.new()
		memory.visits = int(data[key].visits)
		memory.goodwill = int(data[key].goodwill)
		memories[key] = memory


func _get_willing_people(definition: TravellerDef) -> Array[String]:
	var people: Array[String] = []
	for person in definition.names:
		if get_memory(definition, person).goodwill > UNWELCOME_GOODWILL:
			people.append(person)
	return people


func _get_current_memory() -> Memory:
	return memories.get_or_add(get_key(current.definition, current.person), Memory.new())


func _change_goodwill(change: int) -> void:
	var memory := _get_current_memory()
	memory.goodwill = clampi(memory.goodwill + change, UNWELCOME_GOODWILL, MAX_GOODWILL)


# A visit that was never answered counts as one too, but changes nothing else.
func _leave() -> void:
	_get_current_memory().visits += 1
	current = null
	seconds_to_next = rng.randf_range(_rules.min_minutes, _rules.max_minutes) * 60.0
