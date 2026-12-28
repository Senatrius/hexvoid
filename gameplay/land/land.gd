class_name Land extends RefCounted
## What grows around one settlement: fields, forests and the game in them. Every
## kind of [TileDef] works the same way here. Knows nothing about workers; those
## who gather ask it for tiles and take what is ready.

## A tile was planted or cleared.
signal changed
signal gathered(hex: Vector2i)

## One kind of tile on one hex.
class Spot:
	var tile: TileDef
	var hex: Vector2i

	func _init(tile_def: TileDef, at: Vector2i) -> void:
		tile = tile_def
		hex = at

var tiles: Array[TileDef] = []

var _map: RegionMap
var _buildings: Buildings
var _modifiers: Modifiers
# By tile and hex, how many harvests are there, up to the tile's capacity.
var _amounts: Dictionary[TileDef, Dictionary] = {}
# The same hexes, as long as they aren't full. Most of the land always is.
var _growing: Dictionary[TileDef, Dictionary] = {}
# Worked out on first use, forgotten when buildings or bonuses change.
var _speeds: Dictionary[TileDef, Dictionary] = {}
var _spots: Dictionary[Vector2i, Array] = {}


func _init(tile_defs: Array[TileDef], map: RegionMap, buildings: Buildings,
		modifiers: Modifiers) -> void:
	tiles = tile_defs
	_map = map
	_buildings = buildings
	_modifiers = modifiers
	for tile in tiles:
		_amounts[tile] = {}
		_growing[tile] = {}
		for hex in _get_wild_hexes(tile):
			_amounts[tile][hex] = float(tile.capacity)
	buildings.changed.connect(_forget)
	modifiers.changed.connect(_forget)


func tick(delta: float) -> void:
	for tile in _growing:
		_grow(tile, delta)


# --- What is there ---

func has(tile: TileDef, hex: Vector2i) -> bool:
	return _amounts[tile].has(hex)


func get_hexes(tile: TileDef) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	result.assign(_amounts[tile].keys())
	return result


func get_amount(tile: TileDef, hex: Vector2i) -> float:
	return _amounts[tile].get(hex, 0.0)


func set_amount(tile: TileDef, hex: Vector2i, amount: float) -> void:
	_amounts[tile][hex] = clampf(amount, 0.0, tile.capacity)
	if amount < tile.capacity:
		_growing[tile][hex] = true
	else:
		_growing[tile].erase(hex)


func is_ready(tile: TileDef, hex: Vector2i) -> bool:
	return get_amount(tile, hex) >= 1.0


## The tile on a hex that the player planted, or null.
func get_planted(hex: Vector2i) -> TileDef:
	for tile in tiles:
		if tile.origin == TileDef.Origin.PLANTED and has(tile, hex):
			return tile
	return null


func count_planted() -> int:
	var count := 0
	for tile in tiles:
		if tile.origin == TileDef.Origin.PLANTED:
			count += _amounts[tile].size()
	return count


func has_forest(hex: Vector2i) -> bool:
	return tiles.any(func(tile: TileDef) -> bool:
		return tile.origin == TileDef.Origin.FORESTS and has(tile, hex))


## Whether a hex is full of something: a field, a forest, or stones or sand that
## somebody works.
func is_covered(hex: Vector2i) -> bool:
	if _buildings.get_at(hex) != null:
		return false
	return tiles.any(func(tile: TileDef) -> bool:
		match tile.origin:
			TileDef.Origin.PLANTED, TileDef.Origin.FORESTS:
				return has(tile, hex)
			TileDef.Origin.ROCKS, TileDef.Origin.SANDS:
				return has(tile, hex) and not get_gatherers(tile, hex).is_empty()
		return false)


func plant(tile: TileDef, hex: Vector2i) -> void:
	set_amount(tile, hex, 0.0)
	_forget()
	changed.emit()


## Takes everything off a hex for good, and returns what that gives. Things that
## were still growing back give less.
func clear(hex: Vector2i) -> Dictionary[ResourceDef, float]:
	var result: Dictionary[ResourceDef, float] = {}
	var had_any := false
	for tile in tiles:
		if has(tile, hex):
			had_any = true
			var share := get_amount(tile, hex) / tile.capacity
			Amounts.add_all(result, Amounts.times(tile.clearing_yield, share))
			_amounts[tile].erase(hex)
			_growing[tile].erase(hex)
	if had_any:
		_forget()
		changed.emit()
	return result


# --- Gathering ---

## Takes one harvest, after which the tile has to grow again. Empty if nothing is
## ready.
func gather(tile: TileDef, hex: Vector2i) -> Dictionary[ResourceDef, float]:
	if not is_ready(tile, hex):
		return {}
	set_amount(tile, hex, get_amount(tile, hex) - 1.0)
	gathered.emit(hex)
	return get_yield(tile, hex)


## What one harvest gives there, or would give.
func get_yield(tile: TileDef, hex: Vector2i) -> Dictionary[ResourceDef, float]:
	var extra := _modifiers.get_sum(ModifierDef.Stat.YIELD, tile, hex)
	var factor := _modifiers.get_factor(ModifierDef.Stat.YIELD_SHARE, tile, hex)
	var result: Dictionary[ResourceDef, float] = {}
	for resource in tile.yields:
		result[resource] = (tile.yields[resource] + extra) * factor
	return result


## The tile a click on a hex would work, or null. What grows wild can only be
## worked near a building that gathers it.
func get_clickable(hex: Vector2i) -> TileDef:
	for tile in tiles:
		if tile.clicks > 0 and has(tile, hex) and (tile.origin == TileDef.Origin.PLANTED
				or not get_gatherers(tile, hex).is_empty()):
			return tile
	return null


## One click grows a tile by a fixed share, more with better tools, and gathers it
## right away if that makes it ready. Returns what that gave.
func click(tile: TileDef, hex: Vector2i) -> Dictionary[ResourceDef, float]:
	var amount := get_amount(tile, hex) + _get_click_strength() / tile.clicks
	# Fractions can add up to just short of 1.0, which would cost another click.
	set_amount(tile, hex, 1.0 if absf(amount - 1.0) < Stockpile.CLOSE_ENOUGH else amount)
	return gather(tile, hex)


# --- Growing ---

## Seconds for one harvest to grow there. INF if it doesn't grow by itself.
func get_grow_seconds(tile: TileDef, hex: Vector2i) -> float:
	var speed := get_growth_per_second(tile, hex)
	return INF if speed <= 0.0 else 1.0 / speed


## The same for a tile that is looked after, whether something is planted there and
## in reach already or not. Tells the player what a place is worth.
func get_expected_grow_seconds(tile: TileDef, hex: Vector2i) -> float:
	var speed := _get_natural_growth(tile, hex)
	return INF if speed <= 0.0 else 1.0 / speed


func get_growth_per_second(tile: TileDef, hex: Vector2i) -> float:
	var speeds: Dictionary = _speeds.get_or_add(tile, {})
	if not speeds.has(hex):
		speeds[hex] = _work_out_growth(tile, hex)
	return speeds[hex]


# --- Reach ---

## How far a building works, or would work on [param hex].
func get_reach(definition: BuildingDef, hex: Vector2i) -> int:
	return definition.gathering.tile_range \
			+ roundi(_modifiers.get_sum(ModifierDef.Stat.REACH, definition, hex))


## All tiles a building works, or would work if it stood on [param hex].
func get_spots(definition: BuildingDef, hex: Vector2i) -> Array[Spot]:
	var spots: Array[Spot] = []
	if definition.gathering == null:
		return spots
	for near in HexMath.hexes_in_range(hex, get_reach(definition, hex)):
		for tile in definition.gathering.resource_tiles:
			if has(tile, near):
				spots.append(Spot.new(tile, near))
	return spots


## The tiles of a building that stands. Asked every tick, so remembered.
func get_spots_of(building: BuildingInstance) -> Array[Spot]:
	if not _spots.has(building.position):
		_spots[building.position] = get_spots(building.definition, building.position)
	return _spots[building.position]


## The buildings that gather a kind of tile on a hex.
func get_gatherers(tile: TileDef, hex: Vector2i) -> Array[BuildingInstance]:
	return get_gatherers_of(tile).filter(func(building: BuildingInstance) -> bool:
		return HexMath.distance(building.position, hex) \
				<= get_reach(building.definition, building.position))


## All buildings that gather a kind of tile, wherever they stand.
func get_gatherers_of(tile: TileDef) -> Array[BuildingInstance]:
	return _buildings.get_workplaces().filter(func(building: BuildingInstance) -> bool:
		return building.definition.gathering != null \
				and building.definition.gathering.resource_tiles.has(tile))


# --- Saving ---

func to_save_data() -> Dictionary:
	var data := {}
	for tile in tiles:
		data[String(tile.id)] = Dictionary(_amounts[tile])
	return data


func load_save_data(data: Dictionary) -> void:
	for tile in tiles:
		# A kind of tile that is newer than the save keeps its fresh start, but not
		# below what has been built since.
		if not data.has(String(tile.id)):
			for building in _buildings.get_all():
				_amounts[tile].erase(building.position)
			continue
		_amounts[tile].clear()
		_growing[tile].clear()
		var saved: Dictionary = data[String(tile.id)]
		for hex: Vector2i in saved:
			set_amount(tile, hex, saved[hex])
	_forget()


# Where a kind of tile is from the start.
func _get_wild_hexes(tile: TileDef) -> Array[Vector2i]:
	var terrain := _map.terrain
	match tile.origin:
		TileDef.Origin.FORESTS:
			return terrain.forests.keys()
		TileDef.Origin.ROCKS:
			return _get_open_ground(TerrainMap.Ground.ROCK)
		TileDef.Origin.SANDS:
			return _get_open_ground(TerrainMap.Ground.SAND)
		TileDef.Origin.WATERS:
			return terrain.water.keys()
	return []


func _get_open_ground(kind: TerrainMap.Ground) -> Array[Vector2i]:
	var terrain := _map.terrain
	return terrain.soil.keys().filter(func(hex: Vector2i) -> bool:
		return terrain.ground.get(hex) == kind and not terrain.forests.has(hex) \
				and hex != _buildings.center)


func _get_click_strength() -> float:
	var strength := 1.0
	for building in _buildings.get_all():
		strength = maxf(strength, building.definition.click_strength)
	return strength


func _grow(tile: TileDef, delta: float) -> void:
	var growing := _growing[tile]
	var amounts := _amounts[tile]
	var full: Array[Vector2i] = []
	for hex: Vector2i in growing:
		var amount: float = amounts[hex] + delta * get_growth_per_second(tile, hex)
		if amount >= tile.capacity:
			amount = tile.capacity
			full.append(hex)
		amounts[hex] = amount
	for hex in full:
		growing.erase(hex)


func _work_out_growth(tile: TileDef, hex: Vector2i) -> float:
	var gatherers := get_gatherers(tile, hex)
	if tile.needs_gatherer and gatherers.is_empty():
		return 0.0
	# The best building in reach decides; several don't add up.
	var care := 1.0
	for building in gatherers:
		care = maxf(care, building.definition.gathering.growth_factor)
	return care * _get_natural_growth(tile, hex)


# Harvests per second, by the land and all bonuses but no building.
func _get_natural_growth(tile: TileDef, hex: Vector2i) -> float:
	return tile.get_land_growth(_map.get_soil(hex), _map.get_climate(hex)) \
			* _modifiers.get_factor(ModifierDef.Stat.GROWTH_SPEED, tile, hex) / tile.grow_seconds


func _forget() -> void:
	_speeds.clear()
	_spots.clear()
