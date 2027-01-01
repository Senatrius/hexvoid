class_name TimeAway extends RefCounted
## Works out what a settlement did while the game was closed. Replaying hours tick
## by tick would take far too long, so this uses average production instead. That is
## exact enough because nothing gets built while away.
##
## Supply routes and production out of town are treated as if everything went
## through the camp.

## More steps track the moment a resource runs out more precisely.
const MAX_STEPS := 5000
## Work speeds that gathering is worked out for. Others lie in between.
const SPEED_STEPS := 20

var _settlement: Settlement
var _storage: CampStorage
# What all gatherers bring in per second, for each step of work speed.
var _gathered: Array[Dictionary] = []


## Moves [param settlement] on by [param seconds]. For a longer time that is worked
## out in pieces, [param pieces] is how many, so all together don't take longer.
static func apply(settlement: Settlement, seconds: float, pieces := 1) -> void:
	if seconds > 0.0:
		TimeAway.new(settlement)._run(seconds, maxi(MAX_STEPS / pieces, 1))


func _init(settlement: Settlement) -> void:
	_settlement = settlement
	_storage = settlement.storage


func _run(seconds: float, max_steps: int) -> void:
	_settlement.carriers.deliver_everything()
	_pave_roads(seconds)
	var traffic := _get_traffic()
	for step in SPEED_STEPS + 1:
		_gathered.append(_get_gathered_per_second(float(step) / SPEED_STEPS))
	var step_seconds := maxf(seconds / max_steps, 1.0)
	var remaining := seconds
	while remaining > 0.0:
		var delta := minf(step_seconds, remaining)
		remaining -= delta
		var speed := _settlement.upkeep.get_settlement_speed()
		_gather(speed, delta)
		_mine(delta)
		_settlement.upkeep.consume(delta)
		_produce(delta)
		_settlement.steady_income.tick(delta)
		_settlement.history.tick(delta)
	_settlement.map.tick(seconds)
	_settlement.land.tick(seconds)
	_settlement.land_works.tick(seconds)
	_settlement.roads.settle(traffic, seconds)
	_settlement.trends.start_again()


# --- Roads ---

# Roads appear early on and speed carriers up for the rest of the time, so the
# ways are worked out on the roads that will be there.
func _pave_roads(seconds: float) -> void:
	_settlement.roads.pave(_get_traffic(), seconds)


# How often per second carriers walk where.
func _get_traffic() -> Traffic:
	var traffic := Traffic.new()
	for building in _settlement.buildings.get_all():
		if not building.needs_carrier():
			continue
		var hexes := _settlement.ways.get_way_to_camp(building.position).hexes
		var trips := minf(_get_made_per_second(building), _get_carried_per_second(building)) \
				/ _settlement.stores.get_carrier_load(building.position)
		traffic.add_way(hexes, _settlement.buildings, 2.0 * trips)
	return traffic


func _get_carried_per_second(building: BuildingInstance) -> float:
	return _settlement.carriers.get_carried_per_minute(building.position) / 60.0


func _get_made_per_second(building: BuildingInstance) -> float:
	return Amounts.total(_settlement.goods.get_output_per_minute(building)) / 60.0


# --- Gathering ---

func _gather(speed: float, delta: float) -> void:
	var position := speed * SPEED_STEPS
	var below := clampi(floori(position), 0, SPEED_STEPS - 1)
	for resource: ResourceDef in _gathered[below + 1]:
		var per_second := lerpf(_gathered[below].get(resource, 0.0),
				_gathered[below + 1][resource], position - below)
		_storage.store(resource, per_second * delta)


# Land grows at a fixed rate and workers gather at a fixed rate. Whichever is
# slower decides. Tiles in reach of several buildings are only used once.
func _get_gathered_per_second(speed: float) -> Dictionary[ResourceDef, float]:
	var result: Dictionary[ResourceDef, float] = {}
	var growth := _get_growth()
	for building in _settlement.gathering.get_gatherers():
		var spots := _settlement.land.get_spots_of(building)
		if spots.is_empty():
			continue
		var harvests := speed * building.worker_count * _settlement.work_speed.get_skill(building) \
				* building.definition.gathering.tiles_per_trip / spots[0].tile.work_seconds
		var made: Dictionary[ResourceDef, float] = {}
		var taken := _take(growth, spots, harvests)
		for i in spots.size():
			Amounts.add_all(made, Amounts.times(
					_settlement.land.get_yield(spots[i].tile, spots[i].hex),
					taken[i] * _settlement.work_speed.get_output_factor(building)))
		Amounts.add_all(made, _settlement.side_finds.get_average(building, Amounts.total(made)))
		var carried := _get_carried_per_second(building)
		Amounts.add_all(result, Amounts.times(made,
				minf(1.0, carried / maxf(Amounts.total(made), 0.000001))))
	return result


func _get_growth() -> Dictionary[TileDef, Dictionary]:
	var growth: Dictionary[TileDef, Dictionary] = {}
	for tile in _settlement.land.tiles:
		growth[tile] = {}
	for building in _settlement.gathering.get_gatherers():
		for spot in _settlement.land.get_spots_of(building):
			growth[spot.tile][spot.hex] = \
					_settlement.land.get_growth_per_second(spot.tile, spot.hex)
	return growth


# How often per second workers gather each spot, and takes that from
# [param growth]. Workers go round all of them in turn, so a hex that grows back
# fast is still visited only once a round: each gets at most an equal part, and
# slow ones leave their unused part to the others.
func _take(growth: Dictionary[TileDef, Dictionary], spots: Array[Land.Spot],
		harvests: float) -> PackedFloat64Array:
	var order := range(spots.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return growth[spots[a].tile][spots[a].hex] < growth[spots[b].tile][spots[b].hex])
	var taken := PackedFloat64Array()
	taken.resize(spots.size())
	var left := harvests
	for i in order.size():
		var spot := spots[order[i]]
		var part := minf(growth[spot.tile][spot.hex], left / (order.size() - i))
		taken[order[i]] = part
		growth[spot.tile][spot.hex] -= part
		left -= part
	return taken


func _mine(delta: float) -> void:
	for mine in _settlement.mining.get_mines():
		var output := _settlement.mining.get_output_per_minute(mine)
		var made := Amounts.total(output) / 60.0
		var share := minf(1.0, _get_carried_per_second(mine) / maxf(made, 0.000001))
		_storage.store_all(Amounts.times(output, share * delta / 60.0))


# --- Production ---

# Buildings that need the same scarce ingredient each get a part of it that fits
# what they would use, so none of them takes everything. What is kept in reserve
# stays in stock. Whoever has time left goes on with the next recipe on the work list.
func _produce(delta: float) -> void:
	var producers := _settlement.production.get_producers().filter(
			func(building: BuildingInstance) -> bool: return building.worker_count > 0)
	# Seconds of work each of them can still do.
	var left := PackedFloat64Array()
	var most_recipes := 0
	for building: BuildingInstance in producers:
		left.append(building.worker_count * delta * _settlement.work_speed.get_speed(building))
		most_recipes = maxi(most_recipes,
				_settlement.production.get_work_list(building).size())
	for choice in most_recipes:
		_produce_choice(producers, choice, left)


# Everyone makes the recipe at [param choice] of their work list and uses up some of the
# time in [param left].
func _produce_choice(producers: Array[BuildingInstance], choice: int,
		left: PackedFloat64Array) -> void:
	var batches := PackedFloat64Array()
	var needed: Dictionary[ResourceDef, float] = {}
	for i in producers.size():
		var recipes := _settlement.production.get_work_list(producers[i])
		var wanted := left[i] / recipes[choice].seconds if choice < recipes.size() else 0.0
		batches.append(wanted)
		if wanted > 0.0:
			Amounts.add_all(needed, Amounts.times(
					_settlement.production.get_input(producers[i], recipes[choice]), wanted))
	var shares := _get_shares(needed)
	for i in producers.size():
		if batches[i] > 0.0:
			var recipe := _settlement.production.get_work_list(producers[i])[choice]
			left[i] -= recipe.seconds * _make(producers[i], recipe, batches[i], shares)


func _get_shares(needed: Dictionary[ResourceDef, float]) -> Dictionary[ResourceDef, float]:
	var reserve := _settlement.reserves.get_all()
	var shares: Dictionary[ResourceDef, float] = {}
	for resource in needed:
		var there := maxf(
				_storage.get_amount(resource.id) - reserve.get(resource, 0.0), 0.0)
		shares[resource] = 1.0 if needed[resource] <= there else there / needed[resource]
	return shares


# Returns how many batches it made.
func _make(building: BuildingInstance, recipe: RecipeDef, wanted: float,
		shares: Dictionary[ResourceDef, float]) -> float:
	var input := _settlement.production.get_input(building, recipe)
	var output := _settlement.production.get_batch_of(building, recipe)
	var batches := wanted
	for resource in input:
		batches = minf(batches, wanted * shares[resource])
	# A full product stops the building, as it does while playing.
	for resource in output:
		batches = minf(batches, _storage.get_room(resource) / output[resource])
	for resource in input:
		_storage.add(resource.id, -input[resource] * batches)
	_storage.store_all(Amounts.times(output, batches))
	return batches
