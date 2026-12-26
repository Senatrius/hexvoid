class_name ScoutLayer extends MapLayer
## The scouts on their way, there and back. Drawn every frame.

const SCOUT := Color("e2b75f")
const SIZE := 1.15


func _process(delta: float) -> void:
	forget()
	super(delta)


func _add_all() -> void:
	var way := _world.scouting.way
	if _world.scouting.target == null or way.size() < 2:
		return
	# 0.0 at home, 1.0 at the target, which they reach halfway through.
	var along := 1.0 - absf(_world.scouting.get_progress() * 2.0 - 1.0)
	var steps := along * (way.size() - 1)
	var step := mini(floori(steps), way.size() - 2)
	var place := get_center(way[step]).lerp(get_center(way[step + 1]), steps - step)
	for offset: Vector3 in [Vector3(-0.12, 0, 0.3), Vector3(0.08, 0, 0.42), Vector3(0.2, 0, 0.22)]:
		add(_library.get_plain(PlaceModels.person), Transform3D(
				Basis.from_scale(Vector3.ONE * SIZE), place + offset), SCOUT)
