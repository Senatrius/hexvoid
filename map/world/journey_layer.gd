class_name JourneyLayer extends MapLayer
## Everyone who travels through the world: scouts, settlers, explorers and the wagons
## of trade routes, megaprojects and outposts. At sea, wagons go by boat. Drawn every frame.

const SCOUT := Color("e2b75f")
const SETTLER := Color("e9dcc0")
const EXPLORER := Color("c25b4a")
const DELVER := Color("6d6aa8")
const PERSON_SIZE := 1.15
## Big enough to be seen between trees.
const WAGON_SIZE := 1.6


func _process(delta: float) -> void:
	forget()
	super(delta)


func _add_all() -> void:
	var scouts := _world.scouting.journey
	if scouts != null:
		# They reach the target halfway through and turn round.
		var place := _get_place(scouts.way, 1.0 - absf(scouts.get_progress() * 2.0 - 1.0))
		for offset: Vector3 in [Vector3(-0.12, 0, 0.3), Vector3(0.08, 0, 0.42),
				Vector3(0.2, 0, 0.22)]:
			_add_person(place.origin + offset, SCOUT)
	var settlers := _world.expeditions.journey
	if settlers != null:
		var place := _get_place(settlers.way, settlers.get_progress())
		for offset: Vector3 in [Vector3(-0.32, 0, 0.3), Vector3(0.32, 0, 0.3)]:
			_add_wagon(place.translated_local(offset))
			if not _is_at_sea(place.origin):
				_add_person(place.translated_local(offset + Vector3(0, 0, 0.26)).origin, SETTLER)
	_add_explorers()
	_add_delvers()
	for route in _world.trade.routes:
		if route.journey != null:
			_add_load(route.journey, route.cargo, route.resource)
	for line: SupplyLine in _world.megaprojects.lines.values():
		if line.journey != null:
			_add_load(line.journey, Amounts.total(line.cargo),
					null if line.cargo.is_empty() else line.cargo.keys()[0])
	for outpost in _world.outposts.all:
		if outpost.journey != null:
			_add_load(outpost.journey, outpost.cargo, outpost.definition.gathers)


func _add_explorers() -> void:
	var explorers := _world.explorers
	if not explorers.is_out():
		return
	var next := explorers.position if explorers.way.is_empty() else explorers.way[0]
	var place := _get_place([explorers.position, next], explorers.get_step_progress())
	if _is_at_sea(place.origin):
		_add_wagon(place)
		return
	for i in mini(explorers.count, 5):
		_add_person(place.origin + Vector3(-0.24 + 0.12 * i, 0, 0.34 + 0.1 * (i % 2)), EXPLORER)


func _add_delvers() -> void:
	var delves := _world.delves
	if delves.journey == null:
		return
	var place := _get_place(delves.journey.way, delves.journey.get_progress())
	if _is_at_sea(place.origin):
		_add_wagon(place)
		return
	for i in mini(delves.count, 5):
		_add_person(place.origin + Vector3(-0.24 + 0.12 * i, 0, 0.16 + 0.1 * (i % 2)), DELVER)


# A wagon and what is on it.
func _add_load(journey: Journey, cargo: float, resource: ResourceDef) -> void:
	# Everyone keeps to the right, so nobody meets head-on.
	var place := _get_place(journey.way, journey.get_progress()) \
			.translated_local(Vector3(0, 0, 0.16))
	_add_wagon(place)
	if cargo > 0.0:
		add(_library.get_plain(WorldModels.lump),
				place.translated_local(Vector3(-0.36, 0.02, 0)), resource.map_color)


func _add_wagon(place: Transform3D) -> void:
	add(_library.get_plain(WorldModels.boat if _is_at_sea(place.origin)
			else WorldModels.wagon), place.scaled_local(Vector3.ONE * WAGON_SIZE))


func _add_person(place: Vector3, clothes: Color) -> void:
	add(_library.get_plain(PlaceModels.person),
			Transform3D(Basis.from_scale(Vector3.ONE * PERSON_SIZE), place), clothes)


func _is_at_sea(place: Vector3) -> bool:
	var region := _world.map.get_region(HexMath.from_pixel(Vector2(place.x, place.z), 1.0))
	return region != null and region.kind.is_sea()


# Where on the way someone is, from 0.0 at the start to 1.0 at the target, with +X
# pointing ahead.
static func _get_place(way: Array[Vector2i], along: float) -> Transform3D:
	var steps := along * (way.size() - 1)
	var step := mini(floori(steps), way.size() - 2)
	var from := get_center(way[step])
	var to := get_center(way[step + 1])
	return Transform3D(Basis(Vector3.UP, atan2(from.z - to.z, to.x - from.x)),
			from.lerp(to, steps - step))
