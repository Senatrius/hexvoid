class_name Treasures extends RefCounted
## The treasures of the whole world: how often each was found, and which building it is
## in. Every building has room for one. Moving them costs nothing.

signal changed

class Spot:
	## Of the settlement.
	var region: Vector2i
	var hex: Vector2i

	func _init(in_region: Vector2i, at: Vector2i) -> void:
		region = in_region
		hex = at

var _copies: Dictionary[TreasureDef, int] = {}
var _spots: Dictionary[TreasureDef, Spot] = {}


func has(treasure: TreasureDef) -> bool:
	return _copies.has(treasure)


func get_all() -> Array[TreasureDef]:
	return _copies.keys()


func add(treasure: TreasureDef, world: World) -> void:
	_copies[treasure] = _copies.get(treasure, 0) + 1
	_update(world)


## The second level takes one more of it, the third another two, and so on.
func get_level(treasure: TreasureDef) -> int:
	var level := 0
	var left: int = _copies.get(treasure, 0)
	while left > 0:
		level += 1
		left -= level - 1 if level > 1 else 1
	return level if left == 0 else level - 1


## How many more it takes for the next level.
func get_missing(treasure: TreasureDef) -> int:
	var level := get_level(treasure)
	@warning_ignore("integer_division")
	var needed := 1 + level * (level + 1) / 2
	return needed - _copies.get(treasure, 0)


## Where it is, or null while it lies around.
func get_spot(treasure: TreasureDef) -> Spot:
	return _spots.get(treasure)


## What is in a building, or null.
func get_at(region: Vector2i, hex: Vector2i) -> TreasureDef:
	for treasure in _spots:
		if _spots[treasure].region == region and _spots[treasure].hex == hex:
			return treasure
	return null


## Those the player has that could go into a building, wherever they are now.
func get_fitting(building: BuildingDef) -> Array[TreasureDef]:
	return get_all().filter(func(treasure: TreasureDef) -> bool: return treasure.fits(building))


## Puts one into a building, out of wherever it was. What was in there lies around then.
func put(treasure: TreasureDef, settlement: Settlement, hex: Vector2i, world: World) -> bool:
	var building := settlement.buildings.get_at(hex)
	if not has(treasure) or building == null or not treasure.fits(building.definition):
		return false
	_spots.erase(get_at(settlement.region, hex))
	_spots[treasure] = Spot.new(settlement.region, hex)
	_update(world)
	return true


func take_out(region: Vector2i, hex: Vector2i, world: World) -> void:
	if _spots.erase(get_at(region, hex)):
		_update(world)


## Takes back what was in buildings that are gone. Cheap while nothing is.
func check_buildings(world: World) -> void:
	for treasure: TreasureDef in _spots.keys():
		var settlement := world.get_settlement(_spots[treasure].region)
		var building := settlement.buildings.get_at(_spots[treasure].hex) \
				if settlement != null else null
		if building == null or not treasure.fits(building.definition):
			_spots.erase(treasure)
			_update(world)


func to_save_data() -> Dictionary:
	var data := {}
	for treasure in _copies:
		var spot := get_spot(treasure)
		data[String(treasure.id)] = {"copies": _copies[treasure],
				"spot": [] if spot == null else [spot.region, spot.hex]}
	return data


## After the settlements, because their buildings get the bonuses.
func load_save_data(data: Dictionary, world: World) -> void:
	for id: String in data:
		var treasure: TreasureDef = world.catalog.treasures.get(StringName(id))
		if treasure == null:
			continue
		_copies[treasure] = int(data[id].copies)
		if not data[id].spot.is_empty():
			_spots[treasure] = Spot.new(data[id].spot[0], data[id].spot[1])
	_update(world)


func _update(world: World) -> void:
	for settlement in world.settlements:
		var bonuses: Dictionary[Vector2i, Bonuses.Entry] = {}
		for treasure in _spots:
			if _spots[treasure].region == settlement.region:
				var entry := Bonuses.Entry.new()
				entry.modifiers = treasure.modifiers
				entry.times = treasure.get_strength(get_level(treasure))
				bonuses[_spots[treasure].hex] = entry
		settlement.modifiers.set_treasures(bonuses)
	changed.emit()
