class_name SaveFile
extends RefCounted
## Reads and writes one save as JSON. Only plain data is stored, never objects,
## so a save file from a stranger can't run code.

## Raise this when old saves can no longer be read as they are, and convert
## them in [method read].
const VERSION := 2


## Returns false if the save could not be written. The old save stays intact
## then, because the new one replaces it only once it is complete.
static func write(path: String, data: Dictionary) -> bool:
	var temporary_path := path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		push_warning("Can't write save: %s" % error_string(FileAccess.get_open_error()))
		return false
	var content := {"version": VERSION, "data": JSON.from_native(data)}
	# Full precision, so a loaded game goes on exactly as the saved one would have.
	var was_stored := file.store_string(JSON.stringify(content, "\t", true, true))
	file.close()
	if not was_stored:
		push_warning("Can't write save: the disk may be full")
		return false
	return DirAccess.rename_absolute(
			ProjectSettings.globalize_path(temporary_path),
			ProjectSettings.globalize_path(path)) == OK


## Returns an empty dictionary if there is no usable save. A damaged or newer
## save is kept as a ".broken" copy instead of being overwritten.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary \
			and json.data.get("version") == float(VERSION):
		var data: Variant = JSON.to_native(json.data.get("data"))
		if data is Dictionary:
			return data
	set_aside(path)
	return {}


static func set_aside(path: String) -> void:
	push_warning("Save can't be used, kept as %s.broken" % path)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path),
			ProjectSettings.globalize_path(path + ".broken"))
