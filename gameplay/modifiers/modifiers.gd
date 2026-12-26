class_name Modifiers extends RefCounted
## The one place where all bonuses come together. Research, discoveries and
## blessings put their [ModifierDef]s in here, landmarks are read from the map, and
## every system only asks for the result.
##
## Bonuses from the same kind of source add up. Different kinds multiply, so each
## of them stays worth having. Landmarks don't stack: the strongest counts.

signal changed

enum Source { RESEARCH, DISCOVERY, BLESSING, SKY, PROJECT, LAND }

class Entry:
	var modifiers: Array[ModifierDef] = []
	var times := 1

var _map: WorldMap
# By source, then by the id of whatever gives them.
var _entries: Dictionary[Source, Dictionary] = {}
# Results by stat, then definition, then hex. Forgotten whenever anything changes.
var _factors: Dictionary[ModifierDef.Stat, Dictionary] = {}
var _sums: Dictionary[ModifierDef.Stat, Dictionary] = {}


func _init(map: WorldMap) -> void:
	_map = map
	map.land_changed.connect(_forget)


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
	_forget()


## What to multiply something with. 1.0 without any bonus. Leave out
## [param hex] for things that aren't tied to a place.
func get_factor(stat: ModifierDef.Stat, def: DataDef = null,
		hex := WorldMap.NOWHERE) -> float:
	var known := _get_known(_factors, stat, def)
	if not known.has(hex):
		var factor := 1.0
		for sum in _get_sums_by_source(stat, def, hex):
			factor *= maxf(1.0 + sum, 0.0)
		known[hex] = factor
	return known[hex]


## What to add to something. 0.0 without any bonus.
func get_sum(stat: ModifierDef.Stat, def: DataDef = null, hex := WorldMap.NOWHERE) -> float:
	var known := _get_known(_sums, stat, def)
	if not known.has(hex):
		var total := 0.0
		for sum in _get_sums_by_source(stat, def, hex):
			total += sum
		known[hex] = total
	return known[hex]


func _get_known(results: Dictionary, stat: ModifierDef.Stat, def: DataDef) -> Dictionary:
	return results.get_or_add(stat, {}).get_or_add(def, {})


func _get_sums_by_source(stat: ModifierDef.Stat, def: DataDef, hex: Vector2i) -> Array[float]:
	var sums: Array[float] = []
	for source in _entries:
		var sum := 0.0
		for entry: Entry in _entries[source].values():
			sum += entry.times * _add_up(entry.modifiers, stat, def, hex)
		sums.append(sum)
	if hex != WorldMap.NOWHERE:
		sums.append(_get_strongest_landmark(stat, def, hex))
	return sums


func _get_strongest_landmark(stat: ModifierDef.Stat, def: DataDef, hex: Vector2i) -> float:
	var strongest := 0.0
	for at in _map.landmarks:
		var landmark := _map.landmarks[at]
		if landmark.modifiers.is_empty() or HexMath.distance(at, hex) > landmark.reach:
			continue
		var sum := _add_up(landmark.modifiers, stat, def, hex)
		if absf(sum) > absf(strongest):
			strongest = sum
	return strongest


func _add_up(modifiers: Array[ModifierDef], stat: ModifierDef.Stat, def: DataDef,
		hex: Vector2i) -> float:
	var sum := 0.0
	for modifier in modifiers:
		if modifier.stat == stat and modifier.is_for(def) and _is_right_place(modifier, hex):
			sum += modifier.amount
	return sum


func _is_right_place(modifier: ModifierDef, hex: Vector2i) -> bool:
	if modifier.climates.is_empty() and not modifier.only_by_mountain \
			and not modifier.only_watered:
		return true
	if hex == WorldMap.NOWHERE:
		return false
	return (modifier.climates.is_empty() or modifier.climates.has(_map.get_climate(hex))) \
			and (not modifier.only_by_mountain or _map.is_by_mountain(hex)) \
			and (not modifier.only_watered or _map.is_watered(hex))


func _forget() -> void:
	_factors.clear()
	_sums.clear()
	changed.emit()
