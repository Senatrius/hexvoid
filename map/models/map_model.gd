class_name MapModel extends RefCounted
## Something that can be drawn on many hexes at once: one mesh or several, each with
## its own place. Comes from code or from a scene made in the editor or in Blender.

class Part:
	var mesh: Mesh
	var place := Transform3D.IDENTITY

var parts: Array[Part] = []


static func from_mesh(mesh: Mesh) -> MapModel:
	var model := MapModel.new()
	model._add(mesh, Transform3D.IDENTITY)
	return model


## Takes every mesh in a scene, with the materials it has there. Lights, animations
## and scripts are left out.
static func from_scene(scene: PackedScene) -> MapModel:
	var model := MapModel.new()
	var top := scene.instantiate()
	model._add_meshes_in(top, Transform3D.IDENTITY)
	top.free()
	return model


func _add_meshes_in(node: Node, parent_place: Transform3D) -> void:
	var place := parent_place
	if node is Node3D:
		place = parent_place * node.transform
	if node is MeshInstance3D and node.mesh != null:
		_add(_with_own_materials(node), place)
	for child in node.get_children():
		_add_meshes_in(child, place)


func _add(mesh: Mesh, place: Transform3D) -> void:
	var part := Part.new()
	part.mesh = mesh
	part.place = place
	parts.append(part)


# Materials set on the node instead of the mesh would get lost otherwise.
static func _with_own_materials(node: MeshInstance3D) -> Mesh:
	var mesh := node.mesh
	for i in node.get_surface_override_material_count():
		var material := node.get_surface_override_material(i)
		if material != null:
			if mesh == node.mesh:
				mesh = node.mesh.duplicate()
			mesh.surface_set_material(i, material)
	return mesh
