extends SceneTree
## Plays with the [PriceSchedule] and prints the prices it arrives at. Changes no
## files: the prices are suggestions.
##   godot --headless -s res://tools/balance/suggest_prices.gd -- 50 3
## The numbers are hours and map seed.


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var run := SimulatedRun.new(int(arguments[1]) if arguments.size() > 1 else 3)
	var schedule := PriceSchedule.new(run)
	run.play(float(arguments[0]) if arguments.size() > 0 else 50.0)
	run.report.print_summary()
	schedule.print_prices()


# Ends the program even if the run stopped with an error.
func _process(_delta: float) -> bool:
	return true
