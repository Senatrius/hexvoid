class_name WorldMap extends RefCounted
## The land all settlements share, what lies on it and how much of it is known.
## Holds no buildings and no resources.

## Soil or landmarks changed what the land is worth.
signal land_changed
## More of the land came into sight.
signal sight_grew
## A landmark came into sight for the first time.
signal landmark_found(hex: Vector2i)

## Stands for "no hex".
const NOWHERE := Vector2i(-99999, -99999)

var terrain: TerrainMap
## Set of hexes with unexplored ruins.
var ruins: Dictionary[Vector2i, bool] = {}
## What every cave holds. The player only learns it by exploring.
var deposits: Dictionary[Vector2i, ResourceDef] = {}
var explored_caves: Dictionary[Vector2i, bool] = {}
var landmarks: Dictionary[Vector2i, LandmarkDef] = {}
## Roads that are there whatever the traffic: an old road, or ice.
var lasting_roads: Array[Vector2i] = []
## Set of hexes that great projects cover. Nothing else fits there.
var project_hexes: Dictionary[Vector2i, bool] = {}
## Set of hexes the player can see. Nothing can be done outside of it.
var revealed: Dictionary[Vector2i, bool] = {}

# Sets of hexes: rivers and lakes that froze over, and land next to open water.
var _frozen_water: Dictionary[Vector2i, bool] = {}
var _watered: Dictionary[Vector2i, bool] = {}
# Seconds the world has run, by which land gets better.
var _clock := 0.0
# How many steps each soil-improving landmark has made the land better.
var _soil_steps: Dictionary[Vector2i, int] = {}


func _init(land: TerrainMap, layout: StartingLayout) -> void:
	terrain = land
	ruins = layout.ruins.duplicate()
	deposits = layout.deposits
	landmarks = layout.landmarks
	_sort_water()
	lasting_roads = layout.old_roads + layout.ice + _frozen_water.keys()


func tick(delta: float) -> void:
	_clock += delta
	_improve_soil()


# --- Sight ---

func reveal_around(center: Vector2i, radius: int) -> void:
	var known_before := revealed.size()
	for hex in HexMath.hexes_in_range(center, radius):
		if terrain.has_hex(hex) and not revealed.has(hex):
			revealed[hex] = true
			if landmarks.has(hex):
				landmark_found.emit(hex)
	if revealed.size() > known_before:
		sight_grew.emit()


func is_unexplored_cave(hex: Vector2i) -> bool:
	return deposits.has(hex) and revealed.has(hex) and not explored_caves.has(hex)


## What an explored cave holds, or null.
func get_known_deposit(hex: Vector2i) -> ResourceDef:
	return deposits[hex] if explored_caves.has(hex) else null


# --- The land ---

## The climate there, except that a hot spring makes cold land around it mild.
func get_climate(hex: Vector2i) -> TerrainMap.Climate:
	var climate := terrain.get_climate(hex)
	if climate in [TerrainMap.Climate.FREEZING, TerrainMap.Climate.COLD] \
			and get_landmark_strength(hex, LandmarkDef.Effect.WARM_LAND) > 0.0:
		return TerrainMap.Climate.TEMPERATE
	return climate


func is_by_mountain(hex: Vector2i) -> bool:
	return HexMath.neighbors(hex).any(
			func(near: Vector2i) -> bool: return terrain.mountains.has(near))


## A frozen river, or part of a frozen lake.
func is_ice(hex: Vector2i) -> bool:
	return _frozen_water.has(hex) or (lasting_roads.has(hex) \
			and get_landmark_strength(hex, LandmarkDef.Effect.FROZEN_LAKE) > 0.0)


## A river or lake that isn't frozen.
func is_open_water(hex: Vector2i) -> bool:
	return terrain.water.has(hex) and not _frozen_water.has(hex)


## Land next to open water, where things grow faster.
func is_watered(hex: Vector2i) -> bool:
	return _watered.has(hex)


## Next to a river or lake, frozen or not.
func is_shore(hex: Vector2i) -> bool:
	return HexMath.neighbors(hex).any(
			func(near: Vector2i) -> bool: return terrain.water.has(near))


## A forest that an ancient grove keeps from being cleared.
func is_protected_forest(hex: Vector2i) -> bool:
	return terrain.forests.has(hex) \
			and get_landmark_strength(hex, LandmarkDef.Effect.PROTECTED_FOREST) > 0.0


## The strongest amount of the landmarks with this effect that reach
## [param hex], or 0.0 if none does.
func get_landmark_strength(hex: Vector2i, effect: LandmarkDef.Effect) -> float:
	var strength := 0.0
	for at in landmarks:
		var landmark := landmarks[at]
		if landmark.effect == effect and HexMath.distance(at, hex) <= landmark.reach:
			strength = maxf(strength, landmark.amount)
	return strength


# --- Saving ---

func to_save_data() -> Dictionary:
	return {"ruins": ruins.keys(), "explored_caves": explored_caves.keys(),
			"revealed": revealed.keys(), "clock": _clock, "soil_steps": Dictionary(_soil_steps)}


func load_save_data(data: Dictionary) -> void:
	ruins.clear()
	for hex: Vector2i in data.ruins:
		ruins[hex] = true
	for hex: Vector2i in data.explored_caves:
		if deposits.has(hex):
			explored_caves[hex] = true
	for hex: Vector2i in data.revealed:
		revealed[hex] = true
	_clock = data.clock
	_soil_steps.assign(data.soil_steps)


# Water freezes over in freezing land, except around a hot spring.
func _sort_water() -> void:
	for hex in terrain.water:
		if get_climate(hex) == TerrainMap.Climate.FREEZING:
			_frozen_water[hex] = true
	for hex in terrain.water:
		if is_open_water(hex):
			for near in HexMath.neighbors(hex):
				if terrain.soil.has(near):
					_watered[near] = true


# Clover meadows make the land around them better over time.
func _improve_soil() -> void:
	for hex in landmarks:
		var landmark := landmarks[hex]
		if landmark.effect != LandmarkDef.Effect.IMPROVE_SOIL or landmark.amount <= 0.0:
			continue
		var due := floori(_clock / (landmark.amount * 60.0))
		while _soil_steps.get(hex, 0) < due:
			var poorest := _get_next_soil_to_improve(hex, landmark.reach)
			if poorest == NOWHERE:
				break
			terrain.soil[poorest] = (terrain.soil[poorest] + 1) as TerrainMap.Soil
			_soil_steps[hex] = _soil_steps.get(hex, 0) + 1
			land_changed.emit()


func _get_next_soil_to_improve(center: Vector2i, reach: int) -> Vector2i:
	var best := NOWHERE
	for hex in HexMath.hexes_in_range(center, reach):
		if hex == center or not terrain.soil.has(hex) \
				or terrain.soil[hex] in [TerrainMap.Soil.RICH, TerrainMap.Soil.FROZEN]:
			continue
		if best == NOWHERE or HexMath.distance(hex, center) < HexMath.distance(best, center):
			best = hex
	return best
