class_name Bonuses extends RefCounted
## What research, discoveries, blessings, the sky, great projects, wonders and
## megaprojects give. Counts in the whole world. [Modifiers] works out what that means in one place.

signal changed

enum Source { RESEARCH, DISCOVERY, BLESSING, SKY, PROJECT, LAND, RELIC, WONDER,
		MEGAPROJECT }

class Entry:
	var modifiers: Array[ModifierDef] = []
	var times := 1.0

# By source, then by the id of whatever gives them.
var _entries: Dictionary[Source, Dictionary] = {}


## Sets what one thing gives, replacing what it gave before. [param times] is a
## research level; 0 takes it away.
func set_source(source: Source, id: StringName, modifiers: Array[ModifierDef],
		times := 1) -> void:
	var of_source: Dictionary = _entries.get_or_add(source, {})
	if times <= 0:
		of_source.erase(id)
	else:
		var entry := Entry.new()
		entry.modifiers = modifiers
		entry.times = times
		of_source[id] = entry
	changed.emit()


func get_sources() -> Array[Source]:
	return _entries.keys()


func get_entries(source: Source) -> Array[Entry]:
	var entries: Array[Entry] = []
	entries.assign(_entries[source].values())
	return entries
