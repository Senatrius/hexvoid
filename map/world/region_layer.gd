class_name RegionLayer extends MapLayer
## The regions of the world. All show their climate; those that have been scouted
## have their full colour and show what is there.

## How much of the fog lies over a region nobody has been to.
const FOG_STRENGTH := 0.32
const SCENERY_SIZE := 0.9


func _watch() -> void:
	_connections.add(_world.scouting.returned, func(_region: WorldRegion) -> void: forget())
	_connections.add(_world.projects.changed, forget)
	_connections.add(_world.trade.changed, forget)
	_connections.add(_world.expeditions.arrived,
			func(_settlement: Settlement, _is_new: bool) -> void: forget())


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
		if _world.get_settlement(region.hex) != null:
			_add_settlement(region)
		else:
			_add_scenery(region)
	_add_roads()


# Where wagons go again and again, except over the sea.
func _add_roads() -> void:
	var drawn: Dictionary[Array, bool] = {}
	for route in _world.trade.routes:
		var way := _world.map.get_way(route.from, route.to, _world.scouting.has_boats())
		for i in way.size() - 1:
			for step: Array in [[way[i], way[i + 1]], [way[i + 1], way[i]]]:
				if drawn.has(step) or _world.map.get_region(step[0]).kind.is_sea():
					continue
				drawn[step] = true
				var ahead := get_center(step[1]) - get_center(step[0])
				add(_library.get_plain(LandModels.road), at(step[0], atan2(ahead.x, ahead.z)),
						_style.road)


func _add_settlement(region: WorldRegion) -> void:
	_add_shade(region.hex)
	add(_library.get_plain(WorldModels.town if region.hex == World.HOME
			else WorldModels.village), at(region.hex))
	if region.hex != World.HOME:
		_add_finds(region)
	var gate := _world.catalog.rules.world.gate
	if _world.projects.get_sites_in(region.hex).any(func(site: ProjectSite) -> bool:
			return site.is_finished() and site.definition == gate):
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
	_add_finds(region)


# What scouts tell about.
func _add_finds(region: WorldRegion) -> void:
	if region.has_river:
		add(_library.get_plain(WorldModels.river), at(region.hex), _style.water)
	for i in region.ores.size():
		add(_library.get_plain(WorldModels.lump), at(region.hex).translated_local(
				Vector3(-0.42 + 0.17 * i, 0, 0.62)), region.ores[i].map_color)
