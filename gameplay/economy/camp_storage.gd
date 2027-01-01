class_name CampStorage extends Stockpile
## What a settlement has. Holds only so much of each resource; what comes in
## beyond that goes to the great project that is being built, then to a megaproject, or
## is lost.

## Of the settlement it belongs to.
var region: Vector2i
## Resources people here know about. Things that cost something else aren't shown yet.
var known: Dictionary[StringName, bool] = {}
## Those it has had at least once. Settlers know more from where they came from.
var stocked: Dictionary[StringName, bool] = {}
## What the player spent, as less than 0.0, and what wagons brought or took, all
## added up. Not saved: only how it changes matters, see [StockTrends].
var left_out: Dictionary[StringName, float] = {}
## Everything that ever came in, whatever for.
var came: Dictionary[StringName, float] = {}
## What homes and workshops used up. Not saved, see [StockHistory].
var used: Dictionary[StringName, float] = {}

## Where the rest goes while the settlement supplies a megaproject, or null.
var supplies: SupplyLine
## Who it shares its stock with, or null.
var shared: SharedStores

var _buildings: Buildings
var _projects: Projects
var _map: RegionMap
var _modifiers: Modifiers
var _rules: StorageRules
var _capacities: Dictionary[ResourceDef, float] = {}


func _init(buildings: Buildings, map: RegionMap, projects: Projects, modifiers: Modifiers,
		in_region: Vector2i, rules: StorageRules) -> void:
	region = in_region
	_buildings = buildings
	_map = map
	_projects = projects
	_modifiers = modifiers
	_rules = rules
	buildings.changed.connect(_forget_capacities)
	buildings.grown.connect(_forget_capacities)
	modifiers.changed.connect(_forget_capacities)


func set_amount(resource_id: StringName, amount: float) -> void:
	super(resource_id, amount)
	if amount > 0.0:
		known[resource_id] = true
		stocked[resource_id] = true


func add(resource_id: StringName, amount: float) -> void:
	super(resource_id, amount)
	var total := came if amount > 0.0 else used
	total[resource_id] = total.get(resource_id, 0.0) + absf(amount)


func is_known(cost: Dictionary[ResourceDef, float]) -> bool:
	return cost.keys().all(func(resource: ResourceDef) -> bool: return known.has(resource.id))


func get_capacity(resource: ResourceDef) -> float:
	return get_own_capacity(resource) if shared == null else shared.get_capacity(resource)


## Without the stores of those it shares with.
func get_own_capacity(resource: ResourceDef) -> float:
	if not _capacities.has(resource):
		_capacities[resource] = _work_out_capacity(resource)
	return _capacities[resource]


## Share more that everything but food has room for with [param levels] more of a
## building that grows in place.
func get_growth(building: BuildingInstance, levels: int) -> float:
	var share := 1.0
	for other in _buildings.get_all():
		share += _get_share(other)
	return levels * building.definition.storage.share / share


## How much more of it has a use: in the camp or for whatever great is being built.
func get_room(resource: ResourceDef) -> float:
	return _get_free_space(resource) \
			+ _projects.get_missing_in(region, resource) \
			+ (0.0 if supplies == null else supplies.get_room(resource))


## Adds what fits, passes the rest on and returns how much of it had a use. A stock
## that is above its cap, after a storehouse was taken down, keeps what it has.
func store(resource: ResourceDef, amount: float) -> float:
	var added := minf(amount, _get_free_space(resource))
	if added > 0.0:
		add(resource.id, added)
	if added < amount and _projects.get_missing_in(region, resource) > 0.0:
		added += _projects.deliver_in(region, resource, amount - added)
	if added < amount and supplies != null:
		added += supplies.take(resource, amount - added)
	return added


## The same for a wagon load, which only comes now and then.
func unload(resource: ResourceDef, amount: float) -> float:
	var before := get_amount(resource.id)
	var stored := store(resource, amount)
	_leave_out(resource, get_amount(resource.id) - before)
	return stored


## For everything the player decides to spend, and for loading wagons.
func pay(cost: Dictionary[ResourceDef, float]) -> bool:
	if not super(cost):
		return false
	for resource in cost:
		_leave_out(resource, -cost[resource])
		used[resource.id] -= cost[resource]
	return true


func store_all(amounts: Dictionary[ResourceDef, float]) -> void:
	for resource in amounts:
		store(resource, amounts[resource])


## Adds what another settlement has and knows.
func merge(other: CampStorage) -> void:
	for id in other.resources:
		resources[id] = get_amount(id) + other.resources[id]
	for id in other.left_out:
		left_out[id] = left_out.get(id, 0.0) + other.left_out[id]
	known.merge(other.known)
	stocked.merge(other.stocked)


## From now on both use the very same stock.
func use_stock_of(other: CampStorage) -> void:
	resources = other.resources
	left_out = other.left_out
	known = other.known
	stocked = other.stocked


func to_save_data() -> Dictionary:
	# Only one of those who share it saves the stock. It is put together again after loading.
	var has_own_stock := shared == null or shared.is_first(self)
	return {"amounts": Dictionary(resources) if has_own_stock else {}, "known": known.keys(),
			"stocked": stocked.keys(), "came": Dictionary(came)}


func load_save_data(data: Dictionary) -> void:
	resources.assign(data.amounts)
	for id: StringName in data.known:
		known[id] = true
	# In older saves both are the same.
	for id: StringName in data.get("stocked", data.known):
		stocked[id] = true
	came.assign(data.get("came", {}))


func _leave_out(resource: ResourceDef, amount: float) -> void:
	left_out[resource.id] = left_out.get(resource.id, 0.0) + amount


func _get_free_space(resource: ResourceDef) -> float:
	return maxf(get_capacity(resource) - get_amount(resource.id), 0.0)


func _forget_capacities() -> void:
	_capacities.clear()


# What a building adds to everything, as a share of what the camp holds by itself.
static func _get_share(building: BuildingInstance) -> float:
	var definition := building.definition
	if definition.storage == null:
		return 0.0
	return definition.storage.share * (1 + building.level if definition.grows_in_place else 1)


func _work_out_capacity(resource: ResourceDef) -> float:
	var by_itself := _rules.base_capacity * resource.storage_scale
	var capacity := by_itself
	for building in _buildings.get_all():
		var spec := building.definition.storage
		if spec == null:
			continue
		capacity += spec.capacity.get(resource, 0.0)
		var strength := 1.0
		if resource.is_food():
			# Natural cold storage makes nearby storehouses count for more.
			strength += _map.get_landmark_strength(
					building.position, LandmarkDef.Effect.FOOD_STORE)
		capacity += by_itself * _get_share(building) * strength
	capacity *= _modifiers.get_factor(ModifierDef.Stat.STORAGE, resource)
	return minf(roundf(capacity), Amounts.MOST)
