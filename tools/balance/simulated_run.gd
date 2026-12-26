class_name SimulatedRun extends RefCounted
## One game from the start, played the way people do: a long first session, then
## short ones with breaks and nights between them, which pass as time away.

signal ticked

const TICK := 0.2
const MAP_SIZE := 2000
const FIRST_SESSION := 2.0
## Hours away, then hours played, over and over.
const DAY: Array[Vector2] = [Vector2(2.0, 0.75), Vector2(4.0, 1.0), Vector2(8.0, 0.75),
		Vector2(3.0, 0.5)]

## Since the start, breaks included.
var hours := 0.0
## Only the time spent playing.
var played := 0.0
var world: World
var player: SimulatedPlayer
var report: BalanceReport


func _init(map_seed: int) -> void:
	var catalog := Catalog.load_all()
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, MAP_SIZE), map_seed,
			catalog.rules.exploration.home_climates)
	world = World.start_new(terrain, StartingLayout.generate(terrain, map_seed, catalog), catalog,
			map_seed)
	# Travellers come by chance. The same map should give the same run.
	world.visits.rng.seed = map_seed
	world.sky.rng.seed = map_seed
	player = SimulatedPlayer.new(world)
	report = BalanceReport.new(world)
	player.bought.connect(report.note_purchase)
	world.projects.finished.connect(report.note_project)
	world.scouting.returned.connect(report.note_scouts)
	world.expeditions.arrived.connect(report.note_settlers)


func play(until: float) -> void:
	_play_session(minf(FIRST_SESSION, until))
	var part := 0
	while hours < until:
		_take_break(minf(DAY[part].x, until - hours))
		_play_session(minf(DAY[part].y, until - hours))
		part = (part + 1) % DAY.size()
	report.print_state("end")


func _play_session(length: float) -> void:
	for i in roundi(length * 3600.0 / TICK):
		world.tick(TICK)
		player.play(TICK)
		hours += TICK / 3600.0
		played += TICK / 3600.0
		report.note_time(hours, played)
		ticked.emit()


func _take_break(length: float) -> void:
	report.note_break(length)
	world.pass_time(length * 3600.0)
	hours += length
	report.note_time(hours, played)
	report.print_state("back")
