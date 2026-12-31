class_name OldSaves
## Changes what older versions of the game saved into what this one expects, before
## anything is loaded from it.


## Some buildings now stand only once and grow instead. Where there are several, the
## first gets as many levels as the others are worth, and the others make room.
static func join_buildings(settlement: Dictionary, catalog: Catalog) -> void:
	var first: Dictionary[BuildingDef, Vector2i] = {}
	var buildings: Dictionary = settlement.buildings
	var spent: Dictionary = settlement.construction.spent
	for hex: Vector2i in buildings.keys():
		var definition: BuildingDef = catalog.buildings.get(StringName(buildings[hex].id))
		if definition == null or not definition.grows_in_place:
			continue
		if not first.has(definition):
			first[definition] = hex
			continue
		var kept := first[definition]
		buildings[kept].level += 1 + buildings[hex].level
		buildings.erase(hex)
		if spent.has(hex):
			_add_all(spent.get_or_add(kept, {}), spent[hex])
			spent.erase(hex)


static func _add_all(amounts: Dictionary, more: Dictionary) -> void:
	for id: String in more:
		amounts[id] = amounts.get(id, 0.0) + more[id]
