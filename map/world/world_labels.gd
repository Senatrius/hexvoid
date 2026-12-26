class_name WorldLabels extends HexLabels
## Names on the map of the world: home, what scouts have seen, and whatever the
## player points at.

var _world: World


func show_world(world: World) -> void:
	_world = world


func _draw_all() -> void:
	if _world == null:
		return
	if _world.scouting.target != null:
		_draw_label(_world.scouting.target.hex, _world.scouting.target.display_name,
				_world.scouting.get_progress())
	for region: WorldRegion in _world.map.regions.values():
		if _is_pointed_at(region.hex):
			_draw_label(region.hex, region.display_name)
	for region: WorldRegion in _world.map.regions.values():
		if region.is_scouted:
			_draw_label(region.hex, region.display_name)
