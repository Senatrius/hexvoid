class_name MapModel extends RefCounted
## Something that can be drawn on many hexes at once: one mesh or several, each with
## its own place. Comes from code, or from a scene or mesh made in Blender or the editor.

## Materials whose name ends like this take the colour a thing gets on the map.
const TINT := "_tint"

class Part:
	var mesh: Mesh
	var place := Transform3D.IDENTITY

var parts: Array[Part] = []


static func from_mesh(mesh: Mesh) -> MapModel:
	var model := MapModel.new()
	model._add(mesh, Transform3D.IDENTITY)
	return model


## From a file somebody made, or null if there is nothing to see in it. Takes every
## visible mesh with its materials and textures. Lights, animations and scripts are
## left out.
static func from_resource(resource: Resource) -> MapModel:
	var model := MapModel.new()
	if resource is Mesh:
		model._add(_with_materials(resource, []), Transform3D.IDENTITY)
	elif resource is PackedScene:
		var top: Node = resource.instantiate()
		model._add_meshes_in(top, Transform3D.IDENTITY)
		top.free()
	return null if model.parts.is_empty() else model


func count_triangles() -> int:
	var count := 0
	for part in parts:
		count += part.mesh.get_faces().size() / 3
	return count


## The box around all of it.
func get_aabb() -> AABB:
	var box := parts[0].place * parts[0].mesh.get_aabb()
	for part in parts:
		box = box.merge(part.place * part.mesh.get_aabb())
	return box


## Whether any of it takes the colour it gets on the map.
func is_tinted() -> bool:
	return parts.any(func(part: Part) -> bool:
		return range(part.mesh.get_surface_count()).any(func(i: int) -> bool:
			return _is_tinted(part.mesh.surface_get_material(i))))


func _add_meshes_in(node: Node, parent_place: Transform3D) -> void:
	var place := parent_place
	if node is Node3D:
		if not node.visible:
			return
		place = parent_place * node.transform
	if node is MeshInstance3D and node.mesh != null:
		_add(_with_materials(node.mesh, _get_own_materials(node)), place)
	for child in node.get_children():
		_add_meshes_in(child, place)


func _add(mesh: Mesh, place: Transform3D) -> void:
	var part := Part.new()
	part.mesh = mesh
	part.place = place
	parts.append(part)


# Materials set on the node instead of the mesh would get lost otherwise.
static func _get_own_materials(node: MeshInstance3D) -> Array[Material]:
	var materials: Array[Material] = []
	for i in node.mesh.get_surface_count():
		materials.append(node.material_override if node.material_override != null
				else node.get_surface_override_material(i))
	return materials


# The mesh itself stays as it is, because others may use it too.
static func _with_materials(mesh: Mesh, own: Array[Material]) -> Mesh:
	var result := mesh
	for i in mesh.get_surface_count():
		var before := mesh.surface_get_material(i)
		var material := before if own.is_empty() or own[i] == null else own[i]
		if _is_tinted(material) and material is BaseMaterial3D:
			material = material.duplicate()
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
		if material != before:
			if result == mesh:
				result = mesh.duplicate()
			result.surface_set_material(i, material)
	return result


static func _is_tinted(material: Material) -> bool:
	return material != null and material.resource_name.ends_with(TINT)
