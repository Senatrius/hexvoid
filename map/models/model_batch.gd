class_name ModelBatch extends Node3D
## Draws many copies of a few models cheaply, all copies of a mesh in one go. Add
## them all, then call [method show_all]. Single ones can be changed afterwards.

class Copies:
	var places: Array[Transform3D] = []
	var colors := PackedColorArray()
	var drawn: Array[MultiMesh] = []

## Off for things that lie flat on the ground.
@export var casts_shadows := true

var _copies: Dictionary[MapModel, Copies] = {}


## Takes everything away. Shows with the next [method show_all].
func clear() -> void:
	for copies: Copies in _copies.values():
		copies.places.clear()
		copies.colors.clear()


## Returns the number of the copy, for [method change].
func add(model: MapModel, place: Transform3D, color := Color.WHITE) -> int:
	if not _copies.has(model):
		_copies[model] = _make_copies(model)
	var copies := _copies[model]
	copies.places.append(place)
	copies.colors.append(color)
	return copies.places.size() - 1


func show_all() -> void:
	for model in _copies:
		var copies := _copies[model]
		for part in model.parts.size():
			var drawn := copies.drawn[part]
			# Setting this always starts over, even if nothing changes.
			if drawn.instance_count != copies.places.size():
				drawn.instance_count = copies.places.size()
			for i in copies.places.size():
				drawn.set_instance_transform(i, copies.places[i] * model.parts[part].place)
				drawn.set_instance_color(i, copies.colors[i])


func change(model: MapModel, number: int, place: Transform3D, color := Color.WHITE) -> void:
	var copies := _copies[model]
	for part in model.parts.size():
		copies.drawn[part].set_instance_transform(number, place * model.parts[part].place)
		copies.drawn[part].set_instance_color(number, color)


func _make_copies(model: MapModel) -> Copies:
	var copies := Copies.new()
	for part in model.parts:
		var drawn := MultiMesh.new()
		drawn.transform_format = MultiMesh.TRANSFORM_3D
		drawn.use_colors = true
		drawn.mesh = part.mesh
		copies.drawn.append(drawn)
		var node := MultiMeshInstance3D.new()
		node.multimesh = drawn
		if not casts_shadows:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	return copies
