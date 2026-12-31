class_name Mining extends RefCounted
## Miners who dig up the deposit below their building, which never runs out. Deep
## mines also bring up some of a second kind, and there can be [SideFinds].

signal produced(hex: Vector2i)

## Fractions can add up to just short of a whole piece.
const DONE := 1.0 - Stockpile.CLOSE_ENOUGH

var _map: RegionMap
var _buildings: Buildings
var _stores: Stores
var _speed: WorkSpeed
var _side_finds: SideFinds
var _all_deposits: Array[ResourceDef] = []
# How much of the next piece of the second kind is there.
var _second_progress: Dictionary[Vector2i, float] = {}


func _init(map: RegionMap, buildings: Buildings, stores: Stores, speed: WorkSpeed,
		side_finds: SideFinds, all_deposits: Array[ResourceDef]) -> void:
	_map = map
	_buildings = buildings
	_stores = stores
	_speed = speed
	_side_finds = side_finds
	_all_deposits = all_deposits
	buildings.removed.connect(_on_building_removed)


func tick(delta: float) -> void:
	for building in get_mines():
		if _stores.has_room(building.position):
			_dig(building, delta * _get_pieces_per_second(building))


func get_mines() -> Array[BuildingInstance]:
	return _buildings.get_all().filter(func(building: BuildingInstance) -> bool:
		return building.definition.is_mine())


func get_deposit(building: BuildingInstance) -> ResourceDef:
	return _map.get_known_deposit(building.position)


## The second kind a deep mine finds, or null. Nobody knows beforehand what lies
## deeper. It follows from the place, so loading a save can't change it.
func get_second_deposit(building: BuildingInstance) -> ResourceDef:
	if building.definition.gathering.second_deposit_share <= 0.0:
		return null
	var weights := PackedFloat32Array()
	var others: Array[ResourceDef] = []
	for resource in _all_deposits:
		if resource != get_deposit(building) and resource.occurance > 0.0:
			others.append(resource)
			weights.append(resource.occurance)
	if others.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([building.position, _buildings.center])
	return others[rng.rand_weighted(weights)]


func get_output_per_minute(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	var pieces := _get_pieces_per_second(building) * 60.0
	return Amounts.times(get_output_per_piece(building), pieces)


## What comes up on average with every piece of the main kind.
func get_output_per_piece(building: BuildingInstance) -> Dictionary[ResourceDef, float]:
	var factor := _speed.get_output_factor(building)
	var output: Dictionary[ResourceDef, float] = {get_deposit(building): factor}
	var second := get_second_deposit(building)
	if second != null:
		output[second] = building.definition.gathering.second_deposit_share * factor
	Amounts.add_all(output, _side_finds.get_average(building, factor))
	return output


func to_save_data() -> Dictionary:
	return {"second_progress": Dictionary(_second_progress)}


func load_save_data(data: Dictionary) -> void:
	_second_progress.assign(data.second_progress)


func _get_pieces_per_second(building: BuildingInstance) -> float:
	return building.worker_count * _speed.get_speed(building) / get_deposit(building).dig_seconds


func _dig(building: BuildingInstance, pieces: float) -> void:
	var hex := building.position
	building.progress += pieces
	while building.progress >= DONE:
		building.progress = maxf(building.progress - 1.0, 0.0)
		var amount := _speed.get_output_factor(building)
		_stores.add(hex, {get_deposit(building): amount})
		_stores.add(hex, _side_finds.dig(building, amount))
		_dig_second(building)
		produced.emit(hex)


func _dig_second(building: BuildingInstance) -> void:
	var second := get_second_deposit(building)
	if second == null:
		return
	var hex := building.position
	var progress: float = _second_progress.get(hex, 0.0) \
			+ building.definition.gathering.second_deposit_share \
			* _speed.get_output_factor(building)
	while progress >= DONE:
		progress = maxf(progress - 1.0, 0.0)
		_stores.add(hex, {second: 1.0})
	_second_progress[hex] = progress


func _on_building_removed(hex: Vector2i) -> void:
	_second_progress.erase(hex)
