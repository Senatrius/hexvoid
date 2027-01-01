class_name WorldLabels extends HexLabels
## Names on the map of the world: settlements with their workers, whatever the player
## points at, and where there is something to find.

var _world: World


func show_world(world: World) -> void:
	_world = world


func _draw_all() -> void:
	if _world == null:
		return
	if _world.explorers.is_out():
		_draw_label(_world.explorers.position, "Explorers  %d" % _world.explorers.count,
				_world.explorers.rations / _world.explorers.most_rations)
	for journey: Journey in [_world.scouting.journey, _world.expeditions.journey]:
		if journey != null:
			_draw_label(journey.get_target(),
					_world.map.get_region(journey.get_target()).get_title(),
					journey.get_progress())
	for hex: Variant in [hovered, selected]:
		if hex != null and _world.get_settlement(hex) == null \
				and _world.outposts.get_at(hex) == null:
			_draw_label(hex, _world.map.get_region(hex).get_title())
	var site := _world.megaprojects.get_current()
	if site != null:
		_draw_label(site.get_target(), site.definition.display_name, site.get_progress())
	var finished := _world.megaprojects.get_finished()
	for definition in finished:
		if definition.kind == MegaprojectDef.Kind.PLACE:
			_draw_label(finished[definition], definition.display_name)
	for settlement in _world.settlements:
		_draw_label(settlement.region, "%s  %d" % [
				_world.get_settlement_name(settlement), settlement.workforce.count])
	for outpost in _world.outposts.all:
		if outpost.is_built:
			_draw_label(outpost.hex, outpost.definition.display_name)
		else:
			_draw_label(outpost.hex, outpost.definition.display_name,
					outpost.journey.get_progress())
	for region: WorldRegion in _world.map.regions.values():
		if region.is_seen and region.has_finds() and _is_free(region):
			_draw_label(region.hex, _name_place(region))
		elif region.is_seen and region.get_delve() != null and _is_free(region):
			_draw_label(region.hex, region.place.display_name if region.is_scouted else "?")
		elif region.is_seen and region.wonder != null \
				and _world.get_settlement(region.hex) == null:
			_draw_label(region.hex, region.wonder.display_name if region.is_scouted else "?")


# Settlements and outposts have a label already.
func _is_free(region: WorldRegion) -> bool:
	return _world.get_settlement(region.hex) == null and _world.outposts.get_at(region.hex) == null


func _name_place(region: WorldRegion) -> String:
	if not region.is_scouted:
		return "?"
	return region.place.display_name if region.guard == null \
			else "%s (%s)" % [region.place.display_name, region.guard.display_name.to_lower()]
