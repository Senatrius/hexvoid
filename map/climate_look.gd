class_name ClimateLook extends Resource
## How a climate changes the light and the colours of the map. Everything multiplies
## what map_view.tscn and map_style.tres say, so white and 1.0 change nothing, and
## tuning the light there still works everywhere. Colours may go above 1.0.

@export_group("Light")
@export var sun := Color.WHITE
@export_range(0.0, 2.0, 0.01) var sun_strength := 1.0
## Light in the shadows.
@export var ambient := Color.WHITE
@export var background := Color.WHITE
@export_range(0.0, 2.0, 0.01) var saturation := 1.0
@export_range(0.5, 1.5, 0.01) var contrast := 1.0

@export_group("On the land")
@export var plants := Color.WHITE
@export var water := Color.WHITE


## Between several looks, all as important as each other. Only the light, because
## things on the land have the look of their own hex.
static func mix_light(looks: Array[ClimateLook]) -> ClimateLook:
	var mixed := ClimateLook.new()
	for i in looks.size():
		mixed.move_light(looks[i], 1.0 / (i + 1))
	return mixed


## Moves the light by a [param share] of the way towards another look.
func move_light(other: ClimateLook, share: float) -> void:
	sun = sun.lerp(other.sun, share)
	sun_strength = lerpf(sun_strength, other.sun_strength, share)
	ambient = ambient.lerp(other.ambient, share)
	background = background.lerp(other.background, share)
	saturation = lerpf(saturation, other.saturation, share)
	contrast = lerpf(contrast, other.contrast, share)
