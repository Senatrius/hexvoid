class_name TestCase extends RefCounted
## Base of all test files, with the checks they use.

var failures := 0


func check(is_right: bool, what: String) -> void:
	if not is_right:
		failures += 1
		print("    not true: ", what)


func check_equal(actual: Variant, expected: Variant, what: String) -> void:
	if actual != expected:
		failures += 1
		print("    %s: %s, expected %s" % [what, actual, expected])


## For numbers that were added up from fractions.
func check_near(actual: float, expected: float, what: String, tolerance := 0.001) -> void:
	if absf(actual - expected) > tolerance:
		failures += 1
		print("    %s: %f, expected %f" % [what, actual, expected])
