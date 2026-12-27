class_name StorageSpec extends Resource
## A building that lets the camp hold more.

## Room added for single resources.
@export var capacity: Dictionary[ResourceDef, float] = {}
## Room added for everything, as a share of what the camp holds by itself. Two of
## them add twice as much, so stores grow steadily instead of ever faster.
@export var share := 0.0
