class_name RecipeDef extends DataDef

@export var input: Dictionary[ResourceDef, float] = {}
@export var output: Dictionary[ResourceDef, float] = {}
## Seconds one worker needs for one batch.
@export var seconds := 10.0
## Clicks on the building for one batch.
@export var clicks := 12
