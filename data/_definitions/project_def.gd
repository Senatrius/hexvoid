class_name ProjectDef extends DataDef
## Something great that is built only once in a world, over several hexes and a long
## time. Changes the whole world for good when it is finished.

## The hexes it covers, seen from the one the player picks, which is (0, 0).
@export var shape: Array[Vector2i] = [Vector2i.ZERO]
@export var stages: Array[ProjectStage] = []
## What it gives once it stands.
@export var modifiers: Array[ModifierDef] = []
## How far it can be seen from.
@export var reveal_radius := 0
## Has to touch a river or lake, and brings its water to every hex it covers.
@export var carries_water := false


func get_hexes(at: Vector2i) -> Array[Vector2i]:
	var hexes: Array[Vector2i] = []
	for offset in shape:
		hexes.append(at + offset)
	return hexes
