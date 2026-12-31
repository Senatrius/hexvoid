class_name Projects extends RefCounted
## The great projects of the world: each stands at most once, and only one is built
## at a time. The settlement it stands in delivers to it, and whatever no longer fits
## into its full camp goes there by itself.

## One was started, finished or given up.
signal changed
signal finished(site: ProjectSite)

## The one being built, or null.
var current: ProjectSite

var _bonuses: Bonuses
var _discoveries: Discoveries
var _rules: BuildingRules
var _all: Array[ProjectDef] = []
var _finished: Array[ProjectSite] = []


func _init(bonuses: Bonuses, discoveries: Discoveries, catalog: Catalog) -> void:
	_bonuses = bonuses
	_discoveries = discoveries
	_rules = catalog.rules.buildings
	_all = catalog.projects.values()


# --- What there is ---

func get_sites() -> Array[ProjectSite]:
	return _finished if current == null else _finished + ([current] as Array[ProjectSite])


## Only those on the land of one settlement.
func get_sites_in(region: Vector2i) -> Array[ProjectSite]:
	return get_sites().filter(func(site: ProjectSite) -> bool: return site.region == region)


func is_building_in(region: Vector2i) -> bool:
	return current != null and current.region == region


## The project that covers a hex on the land of one settlement, or null.
func get_at(region: Vector2i, hex: Vector2i) -> ProjectSite:
	for site in get_sites_in(region):
		if site.get_hexes().has(hex):
			return site
	return null


func is_finished(definition: ProjectDef) -> bool:
	return _finished.any(func(site: ProjectSite) -> bool: return site.definition == definition)


## How many stages of it are done, also while it is still being built.
func get_finished_stages(definition: ProjectDef) -> int:
	if is_finished(definition):
		return definition.stages.size()
	return current.stage if current != null and current.definition == definition else 0


## Whether enough of it stands. 0 [param stages] means all of them.
func has_stages(definition: ProjectDef, stages: int) -> bool:
	return is_finished(definition) \
			or (stages > 0 and get_finished_stages(definition) >= stages)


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
					or definition.get_hexes(hex).any(settlement.map.is_waterside))


func get_places(definition: ProjectDef, settlement: Settlement) -> Array[Vector2i]:
	return settlement.map.revealed.keys().filter(func(hex: Vector2i) -> bool:
		return can_place(definition, hex, settlement))


## Costs nothing yet: everything is delivered bit by bit.
func start(definition: ProjectDef, hex: Vector2i, settlement: Settlement) -> bool:
	if not can_place(definition, hex, settlement):
		return false
	current = ProjectSite.new(definition, settlement.region, hex)
	for covered in current.get_hexes():
		settlement.storage.store_all(settlement.land.clear(covered))
	changed.emit()
	return true


## Brings what the site needs out of the stock of its settlement, at most
## [param share] of each. Returns whether there was anything to bring.
func deliver_from(storage: CampStorage, share := 1.0) -> bool:
	if not is_building_in(storage.region):
		return false
	var did_deliver := false
	# The stage can end on the way, so it is only asked once what it needs.
	var stage := current.stage
	for resource: ResourceDef in current.get_cost().keys():
		if current == null or current.stage != stage:
			break
		var taken := deliver(resource, storage.get_amount(resource.id) * share)
		storage.pay({resource: taken})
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
		changed.emit()
		finished.emit(site)
	return taken


## Gives up what is being built. A part of what went into it comes back.
func abandon(storage: CampStorage) -> void:
	if current == null:
		return
	var refund := Amounts.times(current.get_spent(), _rules.refund_share)
	current = null
	changed.emit()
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
	changed.emit()


func _give(site: ProjectSite) -> void:
	_bonuses.set_source(Bonuses.Source.PROJECT, site.definition.id, site.definition.modifiers)
