extends SceneTree
## Lets a [SimulatedPlayer] play for many hours and prints when it got what and how
## full its stocks were, as data for balancing:
##   godot --headless -s res://tools/balance/run_balance.gd
##   godot --headless -s res://tools/balance/run_balance.gd -- 50 3
## The numbers are hours and map seed. Hours include breaks and nights, which are
## worked out as time away, so 50 hours take a few minutes.


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var hours := float(arguments[0]) if arguments.size() > 0 else 50.0
	var map_seed := int(arguments[1]) if arguments.size() > 1 else 3
	_run(hours, map_seed)


# Ends the program even if the run stopped with an error.
func _process(_delta: float) -> bool:
	return true


func _run(hours: float, map_seed: int) -> void:
	print("Map %d, %d hours" % [map_seed, hours])
	var run := SimulatedRun.new(map_seed)
	run.play(hours)
	run.report.print_summary()
