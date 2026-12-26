class_name Projects extends RefCounted
## The great projects of the world: each stands at most once, and only one is built
## at a time. Settlements deliver to it, and whatever no longer fits into a full
## camp goes there by itself.

signal finished(site: ProjectSite)

## The one being built, or null.
var current: ProjectSite

var _map: WorldMap
var _modifiers: Modifiers
var _discoveries: Discoveries
var _rules: BuildingRules
var _all: Array[ProjectDef] = []
var _finished: Array[ProjectSite] = []


func _init(map: WorldMap, modifiers: Modifiers, discoveries: Discoveries,
		catalog: Catalog) -> void:
	_map = map
	_modifiers = modifiers
	_discoveries = discoveries
	_rules = catalog.rules.buildings
	_all = catalog.projects.values()


# --- What there is ---

func get_sites() -> Array[ProjectSite]:
	return _finished if current == null else _finished + ([current] as Array[ProjectSite])


## The project that covers a hex, or null.
func get_at(hex: Vector2i) -> ProjectSite:
	for site in get_sites():
		if site.get_hexes().has(hex):
			return site
	return null


func is_finished(definition: ProjectDef) -> bool:
	return _finished.any(func(site: ProjectSite) -> bool: return site.definition == definition)


## Whether the player can start it now.
func is_available(definition: ProjectDef) -> bool:
	return current == null and _discoveries.allow(definition) and not is_finished(definition)


func get_available() -> Array[ProjectDef]:
	return _all.filter(is_available)


# --- Building ---

## Every hex it covers has to be free. Trees are cleared. An aqueduct has to begin at
## a river or lake.
func can_place(definition: ProjectDef, hex: Vector2i, settlement: Settlement) -> bool:
	return is_available(definition) \
			and definition.get_hexes(hex).all(settlement.construction.sites.is_free) \
			and (not definition.carries_water
					or definition.get_hexes(hex).any(_map.is_waterside))


func get_places(definition: ProjectDef, settlement: Settlement) -> Array[Vector2i]:
	return _map.revealed.keys().filter(func(hex: Vector2i) -> bool:
		return can_place(definition, hex, settlement))


## Costs nothing yet: everything is delivered bit by bit.
func start(definition: ProjectDef, hex: Vector2i, settlement: Settlement) -> bool:
	if not can_place(definition, hex, settlement):
		return false
	current = ProjectSite.new(definition, hex)
	for covered in current.get_hexes():
		settlement.storage.store_all(settlement.land.clear(covered))
	_update_map()
	return true


## Brings what the site needs out of a settlement's stock, at most
## [param share] of each. Returns whether there was anything to bring.
func deliver_from(storage: CampStorage, share := 1.0) -> bool:
	if current == null:
		return false
	var did_deliver := false
	# The stage can end on the way, so it is only asked once what it needs.
	var stage := current.stage
	for resource: ResourceDef in current.get_cost().keys():
		if current == null or current.stage != stage:
			break
		var taken := deliver(resource, storage.get_amount(resource.id) * share)
		storage.add(resource.id, -taken)
		did_deliver = did_deliver or taken > 0.0
	return did_deliver


## How much more of something the site takes now.
func get_missing(resource: ResourceDef) -> float:
	return 0.0 if current == null else current.get_missing(resource)


## Takes what is needed and returns how much that was.
func deliver(resource: ResourceDef, amount: float) -> float:
	if current == null:
		return 0.0
	var taken := current.deliver(resource, amount)
	if current.is_finished():
		var site := current
		current = null
		_finished.append(site)
		_give(site)
		_update_map()
		finished.emit(site)
	return taken


## Gives up what is being built. A part of what went into it comes back.
func abandon(storage: CampStorage) -> void:
	if current == null:
		return
	var refund := Amounts.times(current.get_spent(), _rules.refund_share)
	current = null
	_update_map()
	storage.store_all(refund)


# --- Saving ---

func to_save_data() -> Dictionary:
	return {"sites": get_sites().map(func(site: ProjectSite) -> Dictionary:
		return site.to_save_data())}


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for saved: Dictionary in data.get("sites", []):
		var site := ProjectSite.from_save_data(saved, catalog)
		if site == null:
			continue
		if site.is_finished():
			_finished.append(site)
			_give(site)
		else:
			current = site
	_update_map()


func _give(site: ProjectSite) -> void:
	_modifiers.set_source(Modifiers.Source.PROJECT, site.definition.id, site.definition.modifiers)
	for hex in site.get_hexes():
		_map.reveal_around(hex, site.definition.reveal_radius)


func _update_map() -> void:
	var channels: Array[Vector2i] = []
	_map.project_hexes.clear()
	for site in get_sites():
		for hex in site.get_hexes():
			_map.project_hexes[hex] = true
		if site.definition.carries_water and site.is_finished():
			channels.append_array(site.get_hexes())
	_map.set_land_works(&"projects", [], channels)
	_map.land_changed.emit()
