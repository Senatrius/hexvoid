extends SceneTree
## Writes every simple shape as a .glb, with the name and folder its replacement needs.
## To start from in Blender, or to see how large something is. Each colour becomes a
## material; those that take a colour on the map are marked for it.
##
## godot --headless -s res://tools/models/export_shapes.gd -- /some/folder
## Without a folder they go to user://model_shapes.

## These have materials of their own in map/models/, which a .glb can't hold.
const LEFT_OUT: Array[String] = ["land/shade", "land/trail", "land/water"]


func _init() -> void:
	# The tree has to be running before anything can be loaded that uses it.
	_export_all.call_deferred()


func _export_all() -> void:
	var arguments := OS.get_cmdline_user_args()
	var folder := "user://model_shapes" if arguments.is_empty() else arguments[0]
	var names := ModelNames.get_all(Catalog.load_all())
	var count := 0
	for model_name in names:
		if model_name in LEFT_OUT:
			continue
		for i in names[model_name].size():
			var file_name := model_name if names[model_name].size() == 1 \
					else "%s_%d" % [model_name, i + 1]
			_export(names[model_name][i].call(), ModelNames.is_tinted(model_name),
					"%s/%s.glb" % [folder, file_name])
			count += 1
	print("%d models in %s" % [count, ProjectSettings.globalize_path(folder)])
	quit()


func _export(shape: ArrayMesh, is_tinted: bool, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var body := MeshInstance3D.new()
	body.name = path.get_file().get_basename()
	body.mesh = _split_by_color(shape, is_tinted)
	var top := Node3D.new()
	top.name = "model"
	top.add_child(body)
	body.owner = top
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_scene(top, state)
	var error := document.write_to_filesystem(state, path)
	if error != OK:
		push_error("%s: %s" % [path, error_string(error)])
	top.free()


# Blender shows materials, but not the colours of single points.
func _split_by_color(shape: ArrayMesh, is_tinted: bool) -> ArrayMesh:
	var arrays := shape.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var surfaces: Dictionary[String, SurfaceTool] = {}
	for i in points.size():
		var color := colors[i].to_html(false)
		if not surfaces.has(color):
			surfaces[color] = SurfaceTool.new()
			surfaces[color].begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[color].set_material(_make_material(color, is_tinted))
		surfaces[color].set_normal(normals[i])
		surfaces[color].add_vertex(points[i])
	var mesh := ArrayMesh.new()
	for surface: SurfaceTool in surfaces.values():
		surface.index()
		surface.commit(mesh)
	return mesh


func _make_material(color: String, is_tinted: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "color_" + color + (MapModel.TINT if is_tinted else "")
	material.albedo_color = Color(color)
	material.roughness = 1.0
	material.metallic_specular = 0.0
	return material
