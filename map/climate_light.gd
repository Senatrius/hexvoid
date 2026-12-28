class_name ClimateLight extends Node
## Changes sun, shadows and colours with the climate of the land in view, slowly
## enough that it is felt more than seen.

## Share of the way that is left after a second.
const LEFT_AFTER_SECOND := 0.15
## Hexes around the middle of the view that count, by distance of the camera.
const HEXES_PER_DISTANCE := 0.2
const FEWEST_HEXES := 2
const MOST_HEXES := 7

var _style: MapStyle
var _sun: DirectionalLight3D
var _environment: Environment
# As set in the scene, which is how temperate land looks.
var _sun_color: Color
var _sun_energy: float
var _ambient_color: Color
var _background_color: Color
var _saturation: float
var _contrast: float

var _now := ClimateLook.new()
var _goal := ClimateLook.new()
# What _goal was made for, so it is only made again after the view moved.
var _seen: Array = []


func setup(style: MapStyle, sun: DirectionalLight3D, environment: Environment) -> void:
	_style = style
	_sun = sun
	_environment = environment
	_sun_color = sun.light_color
	_sun_energy = sun.light_energy
	_ambient_color = environment.ambient_light_color
	_background_color = environment.background_color
	_saturation = environment.adjustment_saturation
	_contrast = environment.adjustment_contrast


## Follows whatever [param view] shows. A new view, or another settlement, starts
## with its own light at once.
func follow(view: HexView, land: Object, delta: float) -> void:
	var middle := HexMath.from_pixel(view.camera.get_middle(), 1.0)
	var reach := clampi(roundi(view.camera.distance * HEXES_PER_DISTANCE),
			FEWEST_HEXES, MOST_HEXES)
	var seen := [view, land, middle, reach]
	if seen != _seen:
		var is_new: bool = _seen.is_empty() or _seen[0] != view or _seen[1] != land
		_seen = seen
		_look_around(view, middle, reach)
		if is_new:
			_now.move_light(_goal, 1.0)
	_now.move_light(_goal, 1.0 - pow(LEFT_AFTER_SECOND, delta))
	_apply()


func _look_around(view: HexView, middle: Vector2i, reach: int) -> void:
	var looks: Array[ClimateLook] = []
	for hex in HexMath.hexes_in_range(middle, reach):
		for climate in view.get_climates(hex):
			looks.append(_style.get_climate_look(climate))
	if not looks.is_empty():
		_goal = ClimateLook.mix_light(looks)


func _apply() -> void:
	_sun.light_color = _sun_color * _now.sun
	_sun.light_energy = _sun_energy * _now.sun_strength
	_environment.ambient_light_color = _ambient_color * _now.ambient
	_environment.background_color = _background_color * _now.background
	_environment.adjustment_saturation = _saturation * _now.saturation
	_environment.adjustment_contrast = _contrast * _now.contrast
