class_name DataDef extends Resource
## What every kind of thing in the game has. Each thing is one file in data/;
## [Catalog] finds it by its folder, so nothing has to be listed anywhere.

## Saves and bonuses refer to this. Never change it once players have saves.
@export var id: StringName
@export var display_name := ""
@export_multiline() var description := ""
@export var icon: Texture2D
@export var map_color := Color.WHITE
## One to three letters, until there are icons.
@export var map_symbol := ""
## How it looks on the map, instead of the simple shape built in code. See
## map/README.md for its size.
@export var map_model: PackedScene
## All of these have to be made before it can be built, made or used.
@export var discovery_req: Array[DiscoveryDef] = []


## The ids a [ModifierDef] can use to mean this. Its own, and wider groups.
func get_groups() -> Array[StringName]:
	return [id]
