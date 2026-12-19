class_name LandmarkDefinition
extends Resource
## A rare natural feature with a lasting effect on the land around it. A map has
## only one or two, so finding one is an event. A new kind is a file like this,
## listed in farm_balance.tres; a new kind of effect also needs code in FarmSim.

## The kind of hex it needs.
enum Spot {
	## Open land without trees.
	OPEN_LAND,
	## Open land next to a mountain.
	NEXT_TO_MOUNTAIN,
	## A forest with forests on at least five of its six sides.
	DEEP_FOREST,
	## Open land with no mountain within 2 hexes.
	FLAT_LAND,
	## Open land with poor soil.
	POOR_LAND,
}

enum Effect {
	## Freezing and cold land within reach counts as temperate: fields grow at full speed and
	## homes burn no extra fuel.
	WARM_LAND,
	## Forests within reach regrow amount times faster and can't be cleared.
	FAST_FORESTS,
	## Land within reach is rich soil from the start.
	RICH_SOIL,
	## The hex is a deposit of [member mineral], found nowhere else, explored
	## and mined like a cave.
	DEPOSIT,
	## Storehouses within reach raise the food cap 1 + amount times as much.
	FOOD_STORE,
	## Fields within reach give amount more food per harvest.
	FIELD_FOOD,
	## A straight line of up to amount hexes of road that never fades, running
	## out from the landmark.
	OLD_ROAD,
	## Open land within reach is ice: nothing can be built there, but carriers
	## cross it at road speed.
	FROZEN_LAKE,
	## Workers at buildings within reach work this share faster.
	LOCAL_WORK_SPEED,
	## Like DEPOSIT, and a mine built there starts as a deep mine.
	OLD_DELVE,
	## Libraries within reach work this share faster.
	KNOWLEDGE_SPEED,
	## Anything built within reach costs this share less.
	BUILD_DISCOUNT,
	## When found, reveals the land within reach and gives amount knowledge.
	LOOKOUT,
	## Every amount minutes the nearest soil within reach that isn't rich gets
	## one step better, from the start of the map.
	IMPROVE_SOIL,
}

## Identifies this in save files, so never change it once players have saves.
@export var id: StringName
@export var display_name := ""
## What it does, for the player.
@export_multiline var description := ""
@export var map_letter := ""
@export var map_color := Color.WHITE

@export_group("Where")
## Leave on for every climate; otherwise only in [member climate].
@export var any_climate := false
@export var climate := TerrainMap.Climate.TEMPERATE
@export var spot := Spot.OPEN_LAND
## How likely it is to be picked against the others. Rarer ones get less.
@export_range(0.0, 100.0, 0.1) var weight := 1.0

@export_group("Effect")
@export var effect := Effect.WARM_LAND
@export_range(0, 6) var reach := 2
@export var amount := 1.0
## What a deposit holds.
@export var mineral: MineralDefinition


## Whether [param hex] is a fitting spot on this land.
func fits(terrain: TerrainMap, hex: Vector2i) -> bool:
	if not terrain.soil.has(hex) or (not any_climate and terrain.get_climate(hex) != climate):
		return false
	var neighbors := HexMath.neighbors(hex)
	match spot:
		Spot.NEXT_TO_MOUNTAIN:
			return not terrain.forests.has(hex) \
					and neighbors.any(func(near: Vector2i) -> bool:
						return terrain.mountains.has(near))
		Spot.DEEP_FOREST:
			return terrain.forests.has(hex) and neighbors.filter(func(near: Vector2i) -> bool:
				return terrain.forests.has(near)).size() >= 5
		Spot.POOR_LAND:
			return not terrain.forests.has(hex) and terrain.soil[hex] == TerrainMap.Soil.POOR
		Spot.FLAT_LAND:
			return not terrain.forests.has(hex) and HexMath.hexes_in_range(hex, 2).all(
					func(near: Vector2i) -> bool: return not terrain.mountains.has(near))
	return not terrain.forests.has(hex)
