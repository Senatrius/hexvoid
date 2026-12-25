class_name StorageSpec extends Resource
## A building that lets the camp hold more.

## Room added for single resources.
@export var capacity: Dictionary[ResourceDef, float] = {}
## Times more room for everything.
@export var factor := 1.0
