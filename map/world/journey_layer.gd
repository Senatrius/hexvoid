class_name JourneyLayer extends MapLayer
## Everyone who travels through the world: scouts, there and back, and wagons with
## settlers. Drawn every frame.

const SCOUT := Color("e2b75f")
const SETTLER := Color("e9dcc0")
const PERSON_SIZE := 1.15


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
			_add_person(place + offset, SCOUT)
	var wagons := _world.expeditions.journey
	if wagons != null:
		var place := _get_place(wagons.way, wagons.get_progress())
		for offset: Vector3 in [Vector3(-0.25, 0, 0.3), Vector3(0.2, 0, 0.36)]:
			add(_library.get_plain(WorldModels.wagon),
					Transform3D(Basis.IDENTITY, place + offset))
			_add_person(place + offset + Vector3(0.26, 0, 0.02), SETTLER)


func _add_person(place: Vector3, clothes: Color) -> void:
	add(_library.get_plain(PlaceModels.person),
			Transform3D(Basis.from_scale(Vector3.ONE * PERSON_SIZE), place), clothes)


# Where on the way someone is, from 0.0 at the start to 1.0 at the target.
static func _get_place(way: Array[Vector2i], along: float) -> Vector3:
	var steps := along * (way.size() - 1)
	var step := mini(floori(steps), way.size() - 2)
	return get_center(way[step]).lerp(get_center(way[step + 1]), steps - step)
