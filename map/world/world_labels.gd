class_name WorldLabels extends HexLabels
## Names on the map of the world: settlements with their workers, what scouts have
## seen, and whatever the player points at.

var _world: World


func show_world(world: World) -> void:
	_world = world


func _draw_all() -> void:
	if _world == null:
		return
	for journey: Journey in [_world.scouting.journey, _world.expeditions.journey]:
		if journey != null:
			_draw_label(journey.get_target(),
					_world.map.get_region(journey.get_target()).display_name,
					journey.get_progress())
	for region: WorldRegion in _world.map.regions.values():
		if _is_pointed_at(region.hex):
			_draw_label(region.hex, region.display_name)
	for region: WorldRegion in _world.map.regions.values():
		var settlement := _world.get_settlement(region.hex)
		if settlement != null:
			_draw_label(region.hex, "%s  %d" % [region.display_name, settlement.workforce.count])
		elif region.is_scouted:
			_draw_label(region.hex, region.display_name)
