class_name RecipeDef extends DataDef

@export var input: Dictionary[ResourceDef, float] = {}
@export var output: Dictionary[ResourceDef, float] = {}
## Seconds one worker needs for one batch.
@export var seconds := 10.0
