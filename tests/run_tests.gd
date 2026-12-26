extends SceneTree
## Runs the tests, headless, from the project folder:
##   godot --headless -s res://tests/run_tests.gd
##   godot --headless -s res://tests/run_tests.gd -- roads
## The second only runs files with that word in their name, which is all it takes
## after changing one system. Every method called test_* in a test_*.gd file is a
## test. Exits with code 1 if a check fails or a script error occurs.

const FOLDERS: Array[String] = ["res://tests/systems", "res://tests/game", "res://tests/map"]


func _initialize() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var arguments := OS.get_cmdline_user_args()
	var word := "" if arguments.is_empty() else arguments[0]
	var count := 0
	var failed := 0
	for folder in FOLDERS:
		for file in ResourceLoader.list_directory(folder):
			if not file.begins_with("test_") or not file.ends_with(".gd") \
					or not (word.is_empty() or file.contains(word)):
				continue
			var script: GDScript = load(folder.path_join(file))
			print(file)
			if script == null or not script.can_instantiate():
				print("  FAIL  doesn't load")
				failed += 1
				continue
			for method in script.get_script_method_list():
				if method.name.begins_with("test_"):
					count += 1
					failed += 0 if _run(script, method.name, errors) else 1
	print("%d tests, %d failed" % [count, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 or count == 0 else 0)


# Every test gets a fresh object, so none can leave something for the next.
func _run(script: GDScript, method: String, errors: ErrorCounter) -> bool:
	var test: TestCase = script.new()
	var errors_before := errors.count
	test.call(method)
	var is_ok := test.failures == 0 and errors.count == errors_before
	print("  %s  %s" % ["ok  " if is_ok else "FAIL", method])
	return is_ok


## Script errors don't stop Godot, so without this they would go unnoticed.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1
