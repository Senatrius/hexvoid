class_name Carriers extends RefCounted
## One free carrier for every building outside the town. It takes what lies in the
## building's store to the camp, or to the building it supplies. Production out of
## town also gets what it lacks brought back.

enum Phase { HOME, GOING, RETURNING }

class Carrier:
	var phase := Phase.HOME
	## Until the end of this leg.
	var seconds_left := 0.0
	var load: Dictionary[ResourceDef, float] = {}
	## This trip goes to the building it supplies, not to the camp.
	var is_to_target := false

var _buildings: Buildings
var _storage: CampStorage
var _stores: Stores
var _ways: Ways
var _roads: Roads
var _production: Production
var _reserves: Reserves
var _carriers: Dictionary[Vector2i, Carrier] = {}


func _init(buildings: Buildings, storage: CampStorage, stores: Stores, ways: Ways,
		roads: Roads, production: Production, reserves: Reserves) -> void:
	_buildings = buildings
	_storage = storage
	_stores = stores
	_ways = ways
	_roads = roads
	_production = production
	_reserves = reserves
	buildings.removed.connect(_on_building_removed)


func tick(delta: float) -> void:
	for building in _buildings.get_all():
		if building.needs_carrier():
			_tick_carrier(building, get_carrier(building.position), delta)


func get_carrier(hex: Vector2i) -> Carrier:
	return _carriers.get_or_add(hex, Carrier.new())


## The most a carrier can take to the camp per minute.
func get_carried_per_minute(hex: Vector2i) -> float:
	var way := _ways.get_way_to_camp(hex)
	return _stores.get_carrier_load(hex) * 60.0 / maxf(2.0 * way.seconds, 0.001) \
			if way.exists() else 0.0


## The part of what a building makes per minute that gets to the camp.
func get_delivered_per_minute(building: BuildingInstance,
		made: Dictionary[ResourceDef, float]) -> Dictionary[ResourceDef, float]:
	if not building.needs_carrier():
		return made
	return Amounts.times(made, minf(1.0, get_carried_per_minute(building.position)
			/ maxf(Amounts.total(made), 0.000001)))


## The way a carrier is on now.
func get_way(hex: Vector2i) -> Ways.Way:
	return _ways.get_way_to_target(hex) if get_carrier(hex).is_to_target \
			else _ways.get_way_to_camp(hex)


## How far along its way a carrier is, from 0.0 at home to 1.0, or -1.0 if it
## isn't on one.
func get_progress(hex: Vector2i) -> float:
	var carrier := get_carrier(hex)
	var way := get_way(hex)
	if carrier.phase == Phase.HOME or not way.exists():
		return -1.0
	var left := clampf(carrier.seconds_left / maxf(way.seconds, 0.001), 0.0, 1.0)
	return 1.0 - left if carrier.phase == Phase.GOING else left


## Everything that waits for a carrier or is carried to the camp or to production.
func get_goods_on_the_way() -> Dictionary[ResourceDef, float]:
	var goods: Dictionary[ResourceDef, float] = {}
	for building in _buildings.get_all():
		if not building.needs_carrier():
			continue
		var carrier := get_carrier(building.position)
		if carrier.phase == Phase.GOING:
			Amounts.add_all(goods, carrier.load)
		for resource in _stores.get_goods(building.position):
			# What production out of town still uses isn't on its way to anyone.
			if building.definition.production == null \
					or _production.is_for_camp(building, resource):
				Amounts.add(goods, resource, _stores.get_amount(building.position, resource))
	return goods


## Hands everything over to the camp at once, for time away. What doesn't fit is
## lost, as always.
func deliver_everything() -> void:
	for building in _buildings.get_all():
		var hex := building.position
		var goods := _stores.get_goods(hex)
		_storage.store_all(goods)
		goods.clear()
		if _carriers.has(hex):
			_storage.store_all(_carriers[hex].load)
			_carriers.erase(hex)


func to_save_data() -> Dictionary:
	var data := {}
	for hex in _carriers:
		var carrier := _carriers[hex]
		data[hex] = {"phase": carrier.phase, "seconds_left": carrier.seconds_left,
				"load": Amounts.to_save_data(carrier.load), "is_to_target": carrier.is_to_target}
	return data


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	for hex: Vector2i in data:
		var carrier := Carrier.new()
		carrier.phase = int(data[hex].phase) as Phase
		carrier.seconds_left = data[hex].seconds_left
		carrier.load = Amounts.from_save_data(data[hex].load, catalog)
		carrier.is_to_target = data[hex].is_to_target
		_carriers[hex] = carrier


func _tick_carrier(building: BuildingInstance, carrier: Carrier, delta: float) -> void:
	var hex := building.position
	# Its target was taken down: the load goes to the camp instead.
	if carrier.is_to_target and _ways.get_target(hex) == RegionMap.NOWHERE:
		carrier.is_to_target = false
	if carrier.phase != Phase.HOME:
		carrier.seconds_left -= delta
	while true:
		match carrier.phase:
			Phase.HOME:
				if not _start_trip(building, carrier):
					carrier.seconds_left = 0.0
					return
				carrier.phase = Phase.GOING
				carrier.seconds_left = minf(carrier.seconds_left, 0.0) + get_way(hex).seconds
			Phase.GOING:
				if carrier.seconds_left > 0.0:
					return
				_arrive(building, carrier)
				_wear_way(hex)
				carrier.phase = Phase.RETURNING
				carrier.seconds_left += get_way(hex).seconds
			Phase.RETURNING:
				if carrier.seconds_left > 0.0:
					return
				_wear_way(hex)
				_stores.add(hex, carrier.load)
				carrier.load = {}
				carrier.phase = Phase.HOME


# Loads the carrier and picks where it goes. False if there is nothing to do.
func _start_trip(building: BuildingInstance, carrier: Carrier) -> bool:
	var hex := building.position
	carrier.is_to_target = false
	if building.definition.production != null:
		return _start_production_trip(building, carrier)
	var goods := _stores.get_goods(hex)
	if goods.is_empty():
		return false
	var user := _buildings.get_at(_ways.get_target(hex))
	var unused: Array[ResourceDef] = []
	if user != null:
		var input := _production.get_ingredients(user)
		unused.assign(goods.keys().filter(
				func(resource: ResourceDef) -> bool: return not input.has(resource)))
		# Goods the other building never takes, such as the second kind of a deep
		# mine, go to the camp once they make a full load, or they fill the store.
		var unused_amount := 0.0
		for resource in unused:
			unused_amount += goods[resource]
		if unused_amount < _stores.get_carrier_load(hex):
			carrier.load = _take_load_for(goods, user, _stores.get_carrier_load(hex))
			if not carrier.load.is_empty():
				carrier.is_to_target = true
				return true
	# What the other building can't take now goes to the camp.
	if not _ways.get_way_to_camp(hex).exists():
		return false
	carrier.load = _take_load(goods, unused, _stores.get_carrier_load(hex))
	return true


func _start_production_trip(building: BuildingInstance, carrier: Carrier) -> bool:
	var goods := _stores.get_goods(building.position)
	var products := goods.keys().filter(func(resource: ResourceDef) -> bool:
		return _production.is_for_camp(building, resource))
	if not _ways.get_way_to_camp(building.position).exists() \
			or (products.is_empty() and not _lacks_supplies(building)):
		return false
	carrier.load = {}
	var room := _stores.get_carrier_load(building.position)
	for resource: ResourceDef in products:
		var taken := Amounts.take(goods, resource, room)
		if taken > 0.0:
			carrier.load[resource] = taken
			room -= taken
	return true


func _arrive(building: BuildingInstance, carrier: Carrier) -> void:
	if carrier.is_to_target:
		_stores.add(_ways.get_target(building.position), carrier.load)
	else:
		# What doesn't fit is lost. Waiting would also hold up the rest of the load.
		_storage.store_all(carrier.load)
	carrier.load = {}
	if building.definition.production != null:
		carrier.load = _take_supplies(building)


# Takes as much as there is room for, the resources in [param first] before the rest.
func _take_load(goods: Dictionary[ResourceDef, float],
		first: Array[ResourceDef], room: float) -> Dictionary[ResourceDef, float]:
	var order := first.duplicate()
	for resource in goods:
		if not order.has(resource):
			order.append(resource)
	var load: Dictionary[ResourceDef, float] = {}
	for resource in order:
		var taken := Amounts.take(goods, resource, room)
		if taken > 0.0:
			load[resource] = taken
			room -= taken
	return load


# Takes what [param user] uses and has room for, at most [param room].
func _take_load_for(goods: Dictionary[ResourceDef, float],
		user: BuildingInstance, room: float) -> Dictionary[ResourceDef, float]:
	var load: Dictionary[ResourceDef, float] = {}
	for resource in _production.get_ingredients(user):
		var taken := Amounts.take(goods, resource,
				minf(room, get_input_room(user.position, resource)))
		if taken > 0.0:
			load[resource] = taken
			room -= taken
	return load


## How much more of an ingredient a building takes in, counting what carriers are
## already bringing.
func get_input_room(hex: Vector2i, resource: ResourceDef) -> float:
	var room := _stores.get_capacity(hex) - _stores.get_amount(hex, resource)
	for from in _carriers:
		if _carriers[from].is_to_target and _carriers[from].phase == Phase.GOING \
				and _ways.get_target(from) == hex:
			room -= _carriers[from].load.get(resource, 0.0)
	return maxf(room, 0.0)


# What a building out of town is short of, compared to a full store.
func _get_wanted(building: BuildingInstance, resource: ResourceDef) -> float:
	return maxf(_stores.get_capacity(building.position)
			- _stores.get_amount(building.position, resource), 0.0)


# Only worth a trip when it can't make one more batch anyway and the camp has some.
func _lacks_supplies(building: BuildingInstance) -> bool:
	var input := _production.get_input(building, _production.get_recipe(building))
	var reserve := _reserves.get_all()
	return input.keys().any(func(resource: ResourceDef) -> bool:
		return _stores.get_amount(building.position, resource) < input[resource] \
				and _storage.get_amount(resource.id) - reserve.get(resource, 0.0) >= 1.0)


# Takes from the camp what a building lacks. Each ingredient gets the part of the
# load that fits how much of it a batch uses.
func _take_supplies(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	var input := _production.get_input(building, _production.get_recipe(building))
	var reserve := _reserves.get_all()
	var supplies: Dictionary[ResourceDef, float] = {}
	for resource in input:
		var share := _stores.get_carrier_load(building.position) * input[resource] \
				/ Amounts.total(input)
		var amount := minf(minf(_get_wanted(building, resource), share),
				_storage.get_amount(resource.id) - reserve.get(resource, 0.0))
		if amount > 0.0:
			_storage.add(resource.id, -amount)
			supplies[resource] = amount
	return supplies


func _wear_way(hex: Vector2i) -> void:
	var traffic := Traffic.new()
	traffic.add_way(get_way(hex).hexes, _buildings)
	_roads.wear(traffic)


func _on_building_removed(hex: Vector2i) -> void:
	_carriers.erase(hex)
