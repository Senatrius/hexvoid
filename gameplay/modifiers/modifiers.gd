class_name Modifiers extends RefCounted
## Works out what all bonuses come to on the land of one settlement: those of the
## whole world from [Bonuses], what the region itself is best at, what its people live
## from, and those of the landmarks on its map. Every system only asks for the result.
##
## Bonuses from the same kind of source add up. Different kinds multiply, so each
## of them stays worth having. Each megaproject multiplies by itself. Landmarks don't
## stack: the strongest counts.

signal changed

var _bonuses: Bonuses
# Null for the one that only answers what isn't tied to a place, such as prices of
# discoveries.
var _map: RegionMap
var _speciality: SpecialityDef
var _calling: CallingDef
# What those of other settlements are good at, once that counts here too.
var _shared: Array[ModifierDef] = []
# By the hex of the building each one is in.
var _treasures: Dictionary[Vector2i, Bonuses.Entry] = {}
# Results by stat, then definition, then hex. Forgotten whenever anything changes.
var _factors: Dictionary[ModifierDef.Stat, Dictionary] = {}
var _sums: Dictionary[ModifierDef.Stat, Dictionary] = {}


func _init(bonuses: Bonuses, map: RegionMap = null, speciality: SpecialityDef = null) -> void:
	_bonuses = bonuses
	_map = map
	_speciality = speciality
	bonuses.changed.connect(_forget)
	if map != null:
		map.land_changed.connect(_forget)


## What the settlement there lives from, see [Callings].
func set_calling(calling: CallingDef) -> void:
	_calling = calling
	_forget()


## What treasures do for single buildings, see [Treasures].
func set_treasures(by_hex: Dictionary[Vector2i, Bonuses.Entry]) -> void:
	if by_hex.is_empty() and _treasures.is_empty():
		return
	_treasures = by_hex
	_forget()


## Those of all settlements. Their weaknesses stay where they are.
func set_shared_callings(callings: Array[CallingDef]) -> void:
	_shared.clear()
	for calling in callings:
		if calling != _calling:
			_shared.append_array(calling.modifiers.filter(
					func(modifier: ModifierDef) -> bool: return modifier.is_helpful()))
	_forget()


## What to multiply something with. 1.0 without any bonus. Leave out
## [param hex] for things that aren't tied to a place.
func get_factor(stat: ModifierDef.Stat, def: DataDef = null,
		hex := RegionMap.NOWHERE) -> float:
	var known := _get_known(_factors, stat, def)
	if not known.has(hex):
		var factor := 1.0
		for sum in _get_sums_by_source(stat, def, hex):
			factor *= maxf(1.0 + sum, 0.0)
		known[hex] = factor
	return known[hex]


## What to add to something. 0.0 without any bonus.
func get_sum(stat: ModifierDef.Stat, def: DataDef = null, hex := RegionMap.NOWHERE) -> float:
	var known := _get_known(_sums, stat, def)
	if not known.has(hex):
		var total := 0.0
		for sum in _get_sums_by_source(stat, def, hex):
			total += sum
		known[hex] = total
	return known[hex]


## The same goods, but with only as much fuel as a workshop still needs, if any.
func save_fuel(goods: Dictionary[ResourceDef, float], workshop: BuildingDef,
		hex: Vector2i) -> Dictionary[ResourceDef, float]:
	var factor := get_factor(ModifierDef.Stat.FUEL_USE, workshop, hex)
	if factor == 1.0:
		return goods
	var saved := goods.duplicate()
	for resource in goods:
		if resource.is_fuel():
			saved[resource] *= factor
			if factor <= 0.0:
				saved.erase(resource)
	return saved


func _get_known(results: Dictionary, stat: ModifierDef.Stat, def: DataDef) -> Dictionary:
	return results.get_or_add(stat, {}).get_or_add(def, {})


func _get_sums_by_source(stat: ModifierDef.Stat, def: DataDef, hex: Vector2i) -> Array[float]:
	var sums: Array[float] = []
	for source in _bonuses.get_sources():
		var sum := 0.0
		for entry in _bonuses.get_entries(source):
			var part := entry.times * _add_up(entry.modifiers, stat, def, hex)
			if source == Bonuses.Source.MEGAPROJECT:
				sums.append(part)
			else:
				sum += part
		sums.append(sum)
	if _speciality != null:
		sums.append(_add_up(_speciality.modifiers, stat, def, hex))
	if _calling != null or not _shared.is_empty():
		sums.append(_add_up(_shared, stat, def, hex)
				+ (0.0 if _calling == null else _add_up(_calling.modifiers, stat, def, hex)))
	if hex != RegionMap.NOWHERE:
		sums.append(_get_strongest_landmark(stat, def, hex))
	# Fields and forests next to it have other hexes, so only the building gets anything.
	if _treasures.has(hex):
		var treasure := _treasures[hex]
		sums.append(treasure.times * _add_up(treasure.modifiers, stat, def, hex))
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
	if hex == RegionMap.NOWHERE:
		return false
	return (modifier.climates.is_empty() or modifier.climates.has(_map.get_climate(hex))) \
			and (not modifier.only_by_mountain or _map.is_by_mountain(hex)) \
			and (not modifier.only_watered or _map.is_watered(hex))


func _forget() -> void:
	_factors.clear()
	_sums.clear()
	changed.emit()
