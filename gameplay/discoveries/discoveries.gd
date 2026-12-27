class_name Discoveries extends RefCounted
## What the whole world has learnt. Counts in every settlement; the one that pays
## is passed in.

var _all: Array[DiscoveryDef] = []
var _made: Dictionary[DiscoveryDef, bool] = {}
var _bonuses: Bonuses
var _modifiers: Modifiers
## Whether what a discovery needs stands somewhere:
## func(discovery: DiscoveryDef) -> bool.
var _has_place: Callable


func _init(all: Array[DiscoveryDef], bonuses: Bonuses, modifiers: Modifiers,
		has_place_for: Callable) -> void:
	_all = all
	_bonuses = bonuses
	_modifiers = modifiers
	_has_place = has_place_for
	for discovery in all:
		if discovery.is_given:
			_learn(discovery)


func get_all() -> Array[DiscoveryDef]:
	return _all


func is_made(discovery: DiscoveryDef) -> bool:
	return discovery == null or _made.has(discovery)


## Whether everything a thing needs first is discovered.
func allow(def: DataDef) -> bool:
	return def.discovery_req.all(is_made)


## Whether it shows on the grid: made, or next to something made. Shown ones that
## can't be made yet are a preview.
func is_revealed(discovery: DiscoveryDef) -> bool:
	return is_made(discovery) or _made.keys().any(func(made: DiscoveryDef) -> bool:
		return HexMath.distance(made.hex, discovery.hex) == 1)


func has_place(discovery: DiscoveryDef) -> bool:
	return (discovery.needs_place == DiscoveryDef.Place.ANYWHERE \
			and discovery.needs_project == null) or _has_place.call(discovery)


## Not made yet, but everything it needs besides its price is there.
func is_available(discovery: DiscoveryDef) -> bool:
	return not is_made(discovery) and allow(discovery) and has_place(discovery)


## What it costs now. A comet can make it cheaper for a while.
func get_cost(discovery: DiscoveryDef) -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(Amounts.times(discovery.cost,
			_modifiers.get_factor(ModifierDef.Stat.DISCOVERY_PRICE)))


func can_make(discovery: DiscoveryDef, storage: CampStorage) -> bool:
	return is_available(discovery) and storage.can_pay(get_cost(discovery))


func make(discovery: DiscoveryDef, storage: CampStorage) -> bool:
	if not can_make(discovery, storage):
		return false
	storage.pay(get_cost(discovery))
	_learn(discovery)
	return true


func to_save_data() -> Dictionary:
	return {"made": _made.keys().map(
			func(discovery: DiscoveryDef) -> String: return String(discovery.id))}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for id: String in data.made:
		var discovery: DiscoveryDef = catalog.discoveries.get(StringName(id))
		if discovery != null:
			_learn(discovery)


func _learn(discovery: DiscoveryDef) -> void:
	_made[discovery] = true
	_bonuses.set_source(Bonuses.Source.DISCOVERY, discovery.id, discovery.modifiers)
