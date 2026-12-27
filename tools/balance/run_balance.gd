extends SceneTree
## Lets a [SimulatedPlayer] play for many hours and prints when it got what and how
## full its stocks were, as data for balancing:
##   godot --headless -s res://tools/balance/run_balance.gd
##   godot --headless -s res://tools/balance/run_balance.gd -- 50 3
##   godot --headless -s res://tools/balance/run_balance.gd -- 250 3 save=/tmp/run
##   godot --headless -s res://tools/balance/run_balance.gd -- 250 3 from=/tmp/run_140.json
## The numbers are hours and map seed. A run can be saved at every break and go on from
## there later, for example with other prices. Hours include breaks and nights, which are
## worked out as time away, so 50 hours take a few minutes.


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var hours := float(arguments[0]) if arguments.size() > 0 else 50.0
	var map_seed := int(arguments[1]) if arguments.size() > 1 else 3
	var options := {}
	for argument in arguments.slice(2):
		options[argument.get_slice("=", 0)] = argument.get_slice("=", 1)
	_run(hours, map_seed, options.get("save", ""), options.get("from", ""))


# Ends the program even if the run stopped with an error.
func _process(_delta: float) -> bool:
	return true


func _run(hours: float, map_seed: int, save_path: String, from_path: String) -> void:
	print("Map %d, %d hours" % [map_seed, hours])
	if not from_path.is_empty() and not FileAccess.file_exists(from_path):
		push_error("There is no run saved at %s" % from_path)
		return
	var run := SimulatedRun.new(map_seed, {} if from_path.is_empty()
			else SaveFile.read(from_path))
	run.play(hours, save_path)
	run.report.print_summary()
