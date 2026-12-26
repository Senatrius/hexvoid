class_name BuildingLayer extends MapLayer
## Everything the player built, great projects included.

## How much of a project has to be done before it is drawn again.
const PROJECT_STEP := 0.01

var _project_progress := 0.0


func _process(delta: float) -> void:
	if _world != null and absf(_get_project_progress() - _project_progress) > PROJECT_STEP:
		forget()
	super(delta)


func _watch() -> void:
	_settlement.buildings.changed.connect(forget)
	_map.land_changed.connect(forget)


func _add_all() -> void:
	for building in _settlement.buildings.get_all():
		_add_shade(building.position)
		add(_library.get_building(building.definition), at(building.position,
				_get_turn(building)))
	_project_progress = _get_project_progress()
	for site in _world.projects.get_sites():
		_add_project(site)


# What stands on a shore faces the water, everything else the player.
func _get_turn(building: BuildingInstance) -> float:
	if building.definition.placement_rules.has(BuildingDef.Placement.SHORE):
		for near in HexMath.neighbors(building.position):
			if _map.terrain.water.has(near):
				var way := get_center(near) - get_center(building.position)
				return atan2(way.x, way.z)
	return 0.0


# Without a model of its own, one hex after the other is built up.
func _add_project(site: ProjectSite) -> void:
	if site.definition.map_model != null:
		add(_library.get_building(site.definition), at(site.position, 0.0,
				Vector3(1.0, maxf(site.get_progress(), PROJECT_STEP), 1.0)))
		return
	var hexes := site.get_hexes()
	for i in hexes.size():
		add(_library.get_plain(LandModels.paving), at(hexes[i]), _style.tilled)
		var done := clampf(site.get_progress() * hexes.size() - i, 0.0, 1.0)
		if done > 0.0:
			add(_library.get_project_block(), at(hexes[i], 0.0, Vector3(1.0, done, 1.0)),
					site.definition.map_color.lerp(MapPalette.STONE, 0.45))


func _get_project_progress() -> float:
	var progress := 0.0
	for site in _world.projects.get_sites():
		progress += site.get_progress() + PROJECT_STEP * 2.0
	return progress
