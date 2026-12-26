class_name RegionLayer extends MapLayer
## The regions of the world. All show their climate; those that have been scouted
## have their full colour and show what is there.

## How much of the fog lies over a region nobody has been to.
const FOG_STRENGTH := 0.32
const SCENERY_SIZE := 0.9


func _watch() -> void:
	_world.scouting.returned.connect(func(_region: WorldRegion) -> void: forget())
	_world.projects.changed.connect(forget)


func _add_all() -> void:
	for region: WorldRegion in _world.map.regions.values():
		if HexMath.neighbors(region.hex).any(func(near: Vector2i) -> bool:
				return _world.map.get_region(near) == null):
			add(_library.get_plain(LandModels.earth), at(region.hex).translated(
					Vector3(0, -0.2, 0) if region.kind.is_sea() else Vector3.ZERO))
		if region.kind.is_sea():
			add(_library.get_water(), at(region.hex), region.kind.map_color)
			continue
		add(_library.get_ground(), at(region.hex), region.kind.map_color if region.is_scouted
				else region.kind.map_color.lerp(_style.fog, FOG_STRENGTH))
		if region.hex == World.HOME:
			_add_home(region)
		else:
			_add_scenery(region)


func _add_home(region: WorldRegion) -> void:
	_add_shade(region.hex)
	add(_library.get_plain(WorldModels.town), at(region.hex))
	var gate := _world.catalog.rules.world.gate
	if gate != null and _world.projects.is_finished(gate):
		add(_library.get_project(gate), Transform3D(Basis.from_scale(Vector3.ONE * 0.26),
				get_center(region.hex) + Vector3(0, 0, 0.55)))


# Peaks can be seen from afar, everything else only once someone has been there.
func _add_scenery(region: WorldRegion) -> void:
	var number := vary(region.hex)
	if region.kind.look == RegionDef.Look.PEAKS:
		_add_shade(region.hex)
		add(_library.get_mountain(number), at(region.hex, (number % 5 - 2) * 0.15),
				Color.WHITE if region.is_scouted else _style.fog.lightened(0.35))
	if not region.is_scouted:
		return
	var place := at(region.hex, some_turn(region.hex), Vector3.ONE * SCENERY_SIZE)
	match region.kind.look:
		RegionDef.Look.TREES, RegionDef.Look.FIRS:
			_add_shade(region.hex)
			add(_library.get_plain(WorldModels.fir_woods
					if region.kind.look == RegionDef.Look.FIRS
					else WorldModels.leafy_woods), place)
		RegionDef.Look.DUNES:
			add(_library.get_plain(WorldModels.dunes), place, region.kind.map_color.lightened(0.12))
	if region.has_river:
		add(_library.get_plain(WorldModels.river), at(region.hex), _style.water)
	for i in region.ores.size():
		add(_library.get_plain(WorldModels.lump), at(region.hex).translated_local(
				Vector3(-0.42 + 0.17 * i, 0, 0.62)), region.ores[i].map_color)
