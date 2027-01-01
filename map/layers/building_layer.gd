class_name BuildingLayer extends MapLayer
## Everything the player built, great projects included.

## How much of a project has to be done before it is drawn again.
const PROJECT_STEP := 0.01
## How much of a wonder still stands before it is restored, and its colour.
const RUIN_HEIGHT := 0.45
const RUIN := Color(0.62, 0.62, 0.6)
## Buildings in the town are turned up to twice this far to either side.
const CROOKED := 0.05
## One that grows in place looks larger after this many levels.
const LEVELS_PER_SIZE := 4

var _project_progress := 0.0


func _process(delta: float) -> void:
	if _world != null and absf(_get_project_progress() - _project_progress) > PROJECT_STEP:
		forget()
	super(delta)


func _watch() -> void:
	_connections.add(_settlement.buildings.changed, forget)
	_connections.add(_settlement.buildings.grown, forget)
	_connections.add(_map.land_changed, forget)


func _add_all() -> void:
	for building in _settlement.buildings.get_all():
		if building.definition.carries_water:
			_add_channel(building.position)
			continue
		_add_shade(building.position)
		_add_building(building)
	_project_progress = _get_project_progress()
	for site in _world.projects.get_sites_in(_settlement.region):
		_add_project(site)


func _add_building(building: BuildingInstance) -> void:
	var number := vary(building.position)
	var place := at(building.position, _get_building_turn(building))
	var yard := _library.get_yard(building.definition, number)
	if not yard.is_empty():
		# Nobody builds perfectly straight.
		place = place.rotated_local(Vector3.UP, (number / 11 % 5 - 2) * CROOKED)
	for i in yard.size():
		add(_library.get_plain(yard[i].make, number + i), place * yard[i].place)
	add(_library.get_building(building.definition, number, _get_size(building)), place)


# Which of its looks a building has.
func _get_size(building: BuildingInstance) -> int:
	if not building.definition.grows_in_place:
		return 0
	return mini(building.level / LEVELS_PER_SIZE, BuildingModels.LARGEST)


# What stands on a shore faces the water, everything else the player.
func _get_building_turn(building: BuildingInstance) -> float:
	if building.definition.placement_rules.has(BuildingDef.Placement.SHORE):
		for near in HexMath.neighbors(building.position):
			if _map.terrain.water.has(near):
				return get_turn(building.position, near)
	return 0.0


# Open towards every river, lake and channel next to it.
func _add_channel(hex: Vector2i) -> void:
	var color := _style.water if _map.has_water(hex) else _style.tilled
	add(_library.get_plain(LandModels.channel_middle), at(hex))
	add(_library.get_plain(LandModels.channel_middle_water), at(hex), color)
	for near in HexMath.neighbors(hex):
		if _map.is_open_water(near) or _map.is_channel(near):
			var turn := get_turn(hex, near)
			add(_library.get_plain(LandModels.channel_arm), at(hex, turn))
			add(_library.get_plain(LandModels.channel_arm_water), at(hex, turn), color)


# Rises as it is built. A ruin stands from the start, but low and grey. Without a shape
# of its own, one hex after the other does.
func _add_project(site: ProjectSite) -> void:
	var model := _library.get_project(site.definition)
	if model != null:
		for hex in site.get_hexes():
			add(_library.get_plain(LandModels.paving), at(hex), _style.paving)
		var done := site.get_progress()
		var least := RUIN_HEIGHT if site.definition is WonderDef else PROJECT_STEP
		add(model, at(site.position, 0.0, Vector3(1.0, maxf(done, least), 1.0)),
				RUIN.lerp(Color.WHITE, done) if site.definition is WonderDef else Color.WHITE)
		return
	var hexes := site.get_hexes()
	for i in hexes.size():
		add(_library.get_plain(LandModels.paving), at(hexes[i]), _style.tilled)
		var done := clampf(site.get_progress() * hexes.size() - i, 0.0, 1.0)
		if done > 0.0:
			add(_library.get_plain(BuildingModels.project_block), at(hexes[i], 0.0, Vector3(1.0, done, 1.0)),
					site.definition.map_color.lerp(MapPalette.STONE, 0.45))


func _get_project_progress() -> float:
	var progress := 0.0
	for site in _world.projects.get_sites_in(_settlement.region):
		progress += site.get_progress() + PROJECT_STEP * 2.0
	return progress
