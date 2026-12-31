class_name RegionLayer extends MapLayer
## The regions of the world as far as they can be seen. All show their climate; those
## that have been scouted have their full colour and show what is there.

## How much of the fog lies over a region nobody has been to.
const FOG_STRENGTH := 0.32
const SCENERY_SIZE := 0.9
const GUARD_SIZE := 1.25
const RELIC := Color("ffe08a")
const WONDER_SIZE := 0.3
const WONDER_SPOT := Vector3(0.1, 0.0, -0.15)


func _watch() -> void:
	_connections.add(_world.scouting.returned,
			func(_region: WorldRegion, _count: int) -> void: forget())
	_connections.add(_world.projects.changed, forget)
	_connections.add(_world.trade.changed, forget)
	_connections.add(_world.outposts.changed, forget)
	_connections.add(_world.explorers.moved, forget)
	_connections.add(_world.explorers.fight_ended,
			func(_region: WorldRegion, _is_won: bool) -> void: forget())
	_connections.add(_world.expeditions.arrived,
			func(_settlement: Settlement, _is_new: bool) -> void: forget())


func _add_all() -> void:
	var fog_hexes: Dictionary[Vector2i, bool] = {}
	for region: WorldRegion in _world.map.regions.values():
		if not region.is_seen:
			continue
		if HexMath.neighbors(region.hex).any(func(near: Vector2i) -> bool:
				return not _is_seen(near)):
			for near in HexMath.neighbors(region.hex):
				if _world.map.regions.has(near) and not _is_seen(near):
					fog_hexes[near] = true
			add(_library.get_plain(LandModels.earth), at(region.hex).translated(
					Vector3(0, -0.2, 0) if region.kind.is_sea() else Vector3.ZERO))
		if region.kind.is_sea():
			add(_library.get_water(), at(region.hex),
					Color(region.kind.map_color, get_shore_mask(region.hex, _is_shore)))
			continue
		add(_library.get_ground(), at(region.hex), region.kind.map_color if region.is_scouted
				else region.kind.map_color.lerp(_style.fog, FOG_STRENGTH))
		if _world.get_settlement(region.hex) != null:
			_add_settlement(region)
		else:
			_add_scenery(region)
	for hex in fog_hexes:
		add(_library.get_plain(LandModels.fog), at(hex), _style.fog)
	_add_roads()


func _is_shore(hex: Vector2i) -> bool:
	return _is_seen(hex) and not _world.map.regions[hex].kind.is_sea()


func _is_seen(hex: Vector2i) -> bool:
	return _world.map.regions.has(hex) and _world.map.regions[hex].is_seen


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
				add(_library.get_plain(LandModels.road),
						at(step[0], get_turn(step[0], step[1])), _style.road)


func _add_settlement(region: WorldRegion) -> void:
	_add_shade(region.hex)
	add(_library.get_plain(WorldModels.town if region.hex == World.HOME
			else WorldModels.village), at(region.hex))
	if region.hex != World.HOME:
		_add_finds(region)
	_add_wonder(region)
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
					else WorldModels.leafy_woods), place,
					_style.get_climate_look(region.kind.climates[0]).plants)
		RegionDef.Look.DUNES:
			add(_library.get_plain(WorldModels.dunes), place, region.kind.map_color.lightened(0.12))
	_add_finds(region)


# What scouts tell about.
func _add_finds(region: WorldRegion) -> void:
	if _world.get_settlement(region.hex) == null:
		_add_wonder(region)
	var outpost := _world.outposts.get_at(region.hex)
	if outpost != null and outpost.is_built:
		add(_library.get_plain(_get_outpost_model(outpost.definition.look)),
				at(region.hex).translated_local(Vector3(-0.1, 0, 0.3)))
	elif region.place != null and _world.get_settlement(region.hex) == null:
		_add_place(region)
	if region.has_river:
		add(_library.get_plain(WorldModels.river), at(region.hex), _style.water)
	for i in region.ores.size():
		add(_library.get_plain(WorldModels.lump), at(region.hex).translated_local(
				Vector3(-0.42 + 0.17 * i, 0, 0.62)), region.ores[i].map_color)


# Much larger than it would be, because it changes the whole world.
func _add_wonder(region: WorldRegion) -> void:
	if region.wonder == null:
		return
	var model := _library.get_project(region.wonder)
	if model != null:
		add(model, Transform3D(Basis.from_scale(Vector3.ONE * WONDER_SIZE),
				get_center(region.hex) + WONDER_SPOT),
				Color.WHITE if _world.projects.is_finished(region.wonder)
				else BuildingLayer.RUIN)


static func _get_outpost_model(look: OutpostDef.Look) -> Callable:
	match look:
		OutpostDef.Look.FIELDS:
			return WorldModels.outpost_fields
		OutpostDef.Look.QUARRY:
			return WorldModels.outpost_quarry
		OutpostDef.Look.STATION:
			return WorldModels.outpost_station
	return WorldModels.outpost


# In front of what grows there. Relics shine until somebody takes them.
func _add_place(region: WorldRegion) -> void:
	var place := at(region.hex).translated_local(Vector3(-0.1, 0, 0.3))
	if region.place.is_relic():
		add(_library.get_plain(WorldModels.shrine), place)
		if region.has_finds():
			add(_library.get_plain(PlaceModels.star_piece),
					place.translated_local(Vector3(0, 0.42, 0)), RELIC)
	else:
		add(_library.get_plain(WorldModels.ruined_houses), place,
				Color.WHITE if region.has_finds() else Color(0.72, 0.72, 0.72))
	if region.guard != null:
		_add_guards(region)


func _add_guards(region: WorldRegion) -> void:
	var is_beast := region.guard.look == GuardDef.Look.BEASTS
	var model := _library.get_plain(WorldModels.beast if is_beast else PlaceModels.person)
	var spots: Array[Vector3] = [Vector3(-0.5, 0, 0.42), Vector3(0.22, 0, 0.55),
			Vector3(-0.2, 0, 0.66)]
	for i in spots.size():
		add(model, at(region.hex, 0.7 * i, Vector3.ONE * GUARD_SIZE).translated(spots[i]),
				region.guard.map_color)
