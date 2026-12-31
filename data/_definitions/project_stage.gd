class_name ProjectStage extends Resource
## One part of a great project. The next one starts when everything for this one
## has been delivered.

@export var display_name := ""
## What the player can do once it is done, for stages that already open something.
@export var opens := ""
@export var cost: Dictionary[ResourceDef, float] = {}
