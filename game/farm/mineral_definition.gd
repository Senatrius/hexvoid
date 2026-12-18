class_name MineralDefinition
extends Resource
## Something that can be mined. Which one a cave holds is unknown until it is
## explored. New minerals only need a new file, listed in farm_balance.tres.

## Identifies this in save files, so never change it once players have saves.
@export var id: StringName
@export var display_name := ""
## One or two letters shown on its mines.
@export var map_letter := ""
@export var map_color := Color.WHITE
## Time one worker needs to dig up one piece.
@export_range(0.1, 600.0, 0.1, "or_greater") var seconds_per_piece := 10.0

@export_group("Occurrence")
## Caves on every map that are certain to hold this mineral.
@export_range(0, 10) var guaranteed_caves := 0
## Whether the guaranteed ones are close to the camp or can be anywhere.
@export var is_near_camp := true
## Chance of filling any other cave, compared with the other minerals.
@export_range(0.0, 100.0, 0.1) var weight := 1.0

## How much of this mineral the camp holds, compared with the usual cap.
@export_range(0.05, 100.0, 0.05, "or_greater") var storage_scale := 1.0
