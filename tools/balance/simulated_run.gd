class_name SimulatedRun extends RefCounted
## One game from the start, played the way people do: a long first session, then
## short ones with breaks and nights between them, which pass as time away.

signal ticked

const TICK := 0.2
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

# Of the day, for the next break.
var _part := 0


func _init(map_seed: int, saved := {}) -> void:
	var catalog := Catalog.load_all()
	if saved.is_empty():
		var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO,
				catalog.rules.exploration.home_size), map_seed, catalog.rules.exploration.home_climates)
		world = World.start_new(terrain, StartingLayout.generate(terrain, map_seed, catalog),
				catalog, map_seed)
	else:
		world = World.from_save_data(saved.world, catalog)
		hours = saved.hours
		played = saved.played
		_part = int(saved.part)
	# Travellers come by chance. The same map should give the same run.
	world.visits.rng.seed = map_seed
	world.sky.rng.seed = map_seed
	player = SimulatedPlayer.new(world, played * 3600.0)
	report = BalanceReport.new(world)
	report.hours = hours
	report.played = played
	player.bought.connect(report.note_purchase)
	world.projects.finished.connect(report.note_project)
	world.scouting.returned.connect(report.note_scouts)
	world.expeditions.arrived.connect(report.note_settlers)
	world.explorers.returned.connect(report.note_finds)
	world.outposts.changed.connect(report.note_outposts)
	world.explorers.fight_began.connect(report.note_guards)
	world.explorers.fight_ended.connect(report.note_fight)


## Up to [param until] hours. With a [param save_path], every break is saved there, so
## the rest can be played again with other numbers.
func play(until: float, save_path := "") -> void:
	if hours <= 0.0:
		_play_session(minf(FIRST_SESSION, until))
	else:
		# Saved right after a break.
		_play_part(until)
	while hours < until:
		_take_break(minf(DAY[_part].x, until - hours))
		if not save_path.is_empty():
			SaveFile.write("%s_%03d.json" % [save_path, roundi(hours)], {"world":
					world.to_save_data(), "hours": hours, "played": played, "part": _part})
		_play_part(until)
	report.print_state("end")


func _play_part(until: float) -> void:
	_play_session(minf(DAY[_part].y, until - hours))
	_part = (_part + 1) % DAY.size()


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
