class_name Gathering extends RefCounted
## Workers who go round the land near their building and bring back what is ready.
## Farmsteads, lumber yards and hunters all work like this; what they gather and
## how long it takes is up to the [TileDef].

## The workers of one building.
class Crew:
	## Seconds until each worker can gather again.
	var cooldowns: Array[float] = []
	## Where they go on looking, so everything in reach gets a turn.
	var next := 0

var _buildings: Buildings
var _land: Land
var _stores: Stores
var _speed: WorkSpeed
var _side_finds: SideFinds
var _crews: Dictionary[Vector2i, Crew] = {}


func _init(buildings: Buildings, land: Land, stores: Stores, speed: WorkSpeed,
		side_finds: SideFinds) -> void:
	_buildings = buildings
	_land = land
	_stores = stores
	_speed = speed
	_side_finds = side_finds
	buildings.removed.connect(_on_building_removed)


func tick(delta: float) -> void:
	for building in get_gatherers():
		_tick_crew(building, delta * _speed.get_speed(building))


func get_gatherers() -> Array[BuildingInstance]:
	return _buildings.get_all().filter(func(building: BuildingInstance) -> bool:
		return building.definition.gathering != null and not building.definition.is_mine())


# --- Numbers for the player ---

## What a building brings in per minute, as long as its carrier keeps up and it
## shares its land with no other building.
func get_output_per_minute(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	var output: Dictionary[ResourceDef, float] = {}
	var share := minf(1.0, building.worker_count * _speed.get_speed(building)
			/ maxf(_get_work_per_second(building), 0.000001))
	var per_minute := share * 60.0 * _speed.get_output_factor(building)
	for spot in _land.get_spots_of(building):
		Amounts.add_all(output, Amounts.times(_land.get_yield(spot.tile, spot.hex),
				per_minute * _land.get_growth_per_second(spot.tile, spot.hex)))
	Amounts.add_all(output, _side_finds.get_average(building, Amounts.total(output)))
	return output


## How many workers it takes to gather everything that grows in reach. More would
## stand around waiting.
func get_useful_worker_count(building: BuildingInstance) -> int:
	return ceili(_get_work_per_second(building) / _speed.get_skill(building)
			- Stockpile.CLOSE_ENOUGH)


## Seconds of work that one second of growth in reach gives.
func _get_work_per_second(building: BuildingInstance) -> float:
	var work := 0.0
	for spot in _land.get_spots_of(building):
		work += _land.get_growth_per_second(spot.tile, spot.hex) * spot.tile.work_seconds
	return work / building.definition.gathering.tiles_per_trip


# --- Saving ---

func to_save_data() -> Dictionary:
	var data := {}
	for hex in _crews:
		data[hex] = {"cooldowns": Array(_crews[hex].cooldowns), "next": _crews[hex].next}
	return data


func load_save_data(data: Dictionary) -> void:
	for hex: Vector2i in data:
		var crew := Crew.new()
		crew.cooldowns.assign(data[hex].cooldowns)
		crew.next = int(data[hex].next)
		_crews[hex] = crew


func _tick_crew(building: BuildingInstance, delta: float) -> void:
	var spots := _land.get_spots_of(building)
	var crew: Crew = _crews.get_or_add(building.position, Crew.new())
	_match_size(crew, building.worker_count, spots)
	for i in crew.cooldowns.size():
		crew.cooldowns[i] -= delta
		if crew.cooldowns[i] > 0.0:
			continue
		var work_seconds := 0.0
		for trip in building.definition.gathering.tiles_per_trip:
			var spot := _gather_next(building, crew, spots)
			if spot == null:
				break
			work_seconds = maxf(work_seconds, spot.tile.work_seconds)
		# Workers with nothing to gather stay ready instead of skipping a turn.
		crew.cooldowns[i] = crew.cooldowns[i] + work_seconds if work_seconds > 0.0 else 0.0


# New workers start with a full wait, so moving them around gains nothing.
func _match_size(crew: Crew, size: int, spots: Array[Land.Spot]) -> void:
	while crew.cooldowns.size() > size:
		crew.cooldowns.pop_back()
	while crew.cooldowns.size() < size:
		crew.cooldowns.append(0.0 if spots.is_empty() else spots[0].tile.work_seconds)


# Null if nothing is ready or there is no room for it.
func _gather_next(building: BuildingInstance, crew: Crew, spots: Array[Land.Spot]) -> Land.Spot:
	if not _stores.has_room(building.position):
		return null
	for step in spots.size():
		var index := (crew.next + step) % spots.size()
		var spot := spots[index]
		if _land.is_ready(spot.tile, spot.hex):
			var goods := Amounts.times(_land.gather(spot.tile, spot.hex),
					_speed.get_output_factor(building))
			_stores.add(building.position, goods)
			_stores.add(building.position, _side_finds.dig(building, Amounts.total(goods)))
			crew.next = (index + 1) % spots.size()
			return spot
	return null


func _on_building_removed(hex: Vector2i) -> void:
	_crews.erase(hex)
