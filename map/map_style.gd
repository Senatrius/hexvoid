class_name MapStyle extends Resource
## Colours of the land, and models for it. The light and the sky are nodes in
## map_view.tscn. Models of buildings and landmarks are in their own data files.

@export_group("Land")
@export var climate_colors: Dictionary[TerrainMap.Climate, Color] = {}
## Light, plants and water in each climate. One without a look changes nothing.
@export var climate_looks: Dictionary[TerrainMap.Climate, ClimateLook] = {}
@export var rock := Color("a5a59e")
## Rock in freezing land, under a little snow.
@export var icy_rock := Color("c3cacd")
@export var sand := Color("cdb98a")
## Poor soil looks a little like the first, rich soil like the second and frozen
## soil like the third.
@export var poor_soil := Color("c2b68c")
@export var rich_soil := Color("5f8a50")
@export var frozen_soil := Color("e6ebec")
@export_range(0.0, 1.0) var soil_strength := 0.4

@export_group("Water and the unknown")
@export var water := Color("6496ae")
@export var ice := Color("b4cfdc")
@export var fog := Color("7c94a3")

@export_group("On the land")
@export var road := Color("c4b08f")
## The paved one between settlements, on the map of the world.
@export var world_road := Color("ddd6c8")
## Dots where a road runs through fields, trees or stones.
@export var trail := Color("ffe5ab")
## Under the town.
@export var paving := Color("ac9f88")
@export var tilled := Color("8f7355")
@export var sprouts := Color("8fa862")

@export_group("Walls")
## How many hexes a town needs, the camp included, before it gets a wall of logs.
@export_range(1, 1000, 1, "or_greater") var palisade_from := 6
## The same for a wall of stone.
@export_range(1, 1000, 1, "or_greater") var stone_wall_from := 12

@export_group("Markers")
@export var hovered := Color("ffffff")
@export var selected := Color("ffc673")
@export var in_reach := Color("ffb185")
@export var placeable := Color("d8ffd0", 0.45)

@export_group("Models")
## Instead of the shapes built in code. See README.md for their size.
@export var ground_model: PackedScene
@export var water_model: PackedScene
@export var mountain_model: PackedScene

var _no_look := ClimateLook.new()


func get_climate_look(climate: TerrainMap.Climate) -> ClimateLook:
	return climate_looks.get(climate, _no_look)


func get_ground_color(map: RegionMap, hex: Vector2i) -> Color:
	var climate := map.get_climate(hex)
	match map.get_ground(hex):
		TerrainMap.Ground.ROCK:
			return icy_rock if climate == TerrainMap.Climate.FREEZING else rock
		TerrainMap.Ground.SAND:
			return sand
	var color := climate_colors[climate]
	match map.get_soil(hex):
		TerrainMap.Soil.POOR:
			return color.lerp(poor_soil, soil_strength)
		TerrainMap.Soil.RICH:
			return color.lerp(rich_soil, soil_strength)
		TerrainMap.Soil.FROZEN:
			return color.lerp(frozen_soil, soil_strength)
	return color
