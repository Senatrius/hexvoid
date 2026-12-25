extends TestCase
## Keeps the balance tools working. Says nothing about how good the balance is.


func test_it_gets_through_the_opening() -> void:
	var run := SimulatedRun.new(3)
	run.report.is_quiet = true
	run.play(0.4)
	var settlement := run.world.current
	check(settlement.workforce.count > 0, "hired someone")
	check(not settlement.buildings.get_homes().is_empty(), "built a home")
	check(settlement.workforce.get_idle_count() == 0, "gives everyone work")


func test_a_price_is_a_share_of_what_was_earned() -> void:
	var run := SimulatedRun.new(3)
	run.report.is_quiet = true
	var schedule := PriceSchedule.new(run)
	run.play(0.12)
	var price: float = schedule.prices["lumber_yard"][run.world.catalog.resources[&"grain"]]
	check(price > 0.0 and price < run.world.current.storage.get_capacity(
			run.world.catalog.resources[&"grain"]), "within what the camp can hold")
	check_equal(PriceSchedule.round_nicely(1234.0), 1200.0, "two digits")
	check_equal(PriceSchedule.round_nicely(6789.0), 7000.0, "steps of five")


## Prices are changed in memory only, but resources are shared: nothing may be left
## behind for the next test or run.
func test_suggesting_prices_leaves_the_data_alone() -> void:
	var resource_path := "res://data/gathering/lumber_yard.tres"
	var before: Dictionary = load(resource_path).first_cost.duplicate()
	var run := SimulatedRun.new(3)
	run.report.is_quiet = true
	var schedule := PriceSchedule.new(run)
	run.play(0.12)
	schedule.restore()
	check_equal(load(resource_path).first_cost, before, "price")
