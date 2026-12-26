class_name LandmarkDef extends DataDef
## A rare natural feature with a lasting effect on the land around it, so finding
## one is an event. Bonuses are [ModifierDef]s; a new kind of [enum Effect] also
## needs code, mostly in [RegionMap].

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

## Things no bonus can describe. Data files keep the numbers, so those of removed
## ones are never used again.
enum Effect {
	## Freezing and cold land within reach counts as temperate: fields grow at full
	## speed and homes burn no extra fuel. Frozen and rocky ground there is normal
	## soil from the start.
	WARM_LAND = 0,
	## Land within reach is rich soil from the start.
	RICH_SOIL = 2,
	## The hex is a deposit of [member mineral], explored and mined like a cave.
	DEPOSIT = 3,
	## Storehouses within reach raise the grain cap 1 + amount times as much.
	FOOD_STORE = 4,
	## A straight line of up to amount hexes of road that never fades, running
	## out from the landmark.
	OLD_ROAD = 6,
	## Open land within reach is ice: nothing can be built there, but carriers
	## cross it at road speed.
	FROZEN_LAKE = 7,
	## Like DEPOSIT, and a mine built there starts one tier higher.
	OLD_DELVE = 9,
	## When found, reveals the land within reach and gives amount knowledge.
	LOOKOUT = 12,
	## Every amount minutes the nearest soil within reach that isn't rich gets
	## one step better, from the start of the map.
	IMPROVE_SOIL = 13,
	## Only its modifiers.
	NONE = 14,
	## Forests within reach can't be cleared.
	PROTECTED_FOREST = 15,
}

@export_group("Where")
## Leave on for every climate; otherwise only in [member climate].
@export var any_climate := false
@export var climate := TerrainMap.Climate.TEMPERATE
@export var spot := Spot.OPEN_LAND
## How likely it is to be picked against the others. Rarer ones get less.
@export_range(0.0, 100.0, 0.1) var weight := 1.0

@export_group("Effect")
@export var effect := Effect.NONE
@export_range(0, 6) var reach := 2
@export var amount := 1.0
## What a deposit holds.
@export var mineral: ResourceDef
## Bonuses for everything within reach.
@export var modifiers: Array[ModifierDef] = []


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
