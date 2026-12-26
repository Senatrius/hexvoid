extends TestCase

const Stat := ModifierDef.Stat

var game := TestWorld.new()
var modifiers: Modifiers


func test_one_source_adds_up_and_different_ones_multiply() -> void:
	_start()
	var half: Array[ModifierDef] = [TestData.modifier(Stat.WORK_SPEED, 0.5)]
	game.world.bonuses.set_source(Bonuses.Source.RESEARCH, &"a", half, 2)
	game.world.bonuses.set_source(Bonuses.Source.RESEARCH, &"b", half)
	check_near(modifiers.get_factor(Stat.WORK_SPEED), 2.5, "1 + 3 x 0.5")
	game.world.bonuses.set_source(Bonuses.Source.BLESSING, &"c", half)
	check_near(modifiers.get_factor(Stat.WORK_SPEED), 3.75, "2.5 x 1.5")
	check_near(modifiers.get_sum(Stat.WORK_SPEED), 2.0, "all added")
	game.world.bonuses.set_source(Bonuses.Source.RESEARCH, &"a", half, 0)
	check_near(modifiers.get_factor(Stat.WORK_SPEED), 2.25, "taken away")
	check_near(modifiers.get_factor(Stat.REACH), 1.0, "nothing else changes")


func test_bonuses_only_reach_their_targets() -> void:
	_start()
	game.world.bonuses.set_source(Bonuses.Source.RESEARCH, &"a",
			[TestData.modifier(Stat.WORK_SPEED, 0.5, [&"camp"]),
			TestData.modifier(Stat.WORK_SPEED, 1.0, [&"production"])])
	check_near(_get_speed(&"camp"), 1.5, "by id")
	check_near(_get_speed(&"smith"), 2.0, "by group")
	check_near(_get_speed(&"farm"), 1.0, "others")


func test_bonuses_can_need_a_place() -> void:
	game.terrain.soil.erase(Vector2i(4, -2))
	game.terrain.mountains[Vector2i(4, -2)] = true
	_start()
	var cold := TestData.modifier(Stat.HEATING, -0.4)
	cold.climates = [TerrainMap.Climate.COLD]
	var rocky := TestData.modifier(Stat.YIELD, 3.0)
	rocky.only_by_mountain = true
	game.world.bonuses.set_source(Bonuses.Source.DISCOVERY, &"a", [cold, rocky])
	check_near(modifiers.get_factor(Stat.HEATING, null, Vector2i(0, -4)), 0.6, "in the cold")
	check_near(modifiers.get_factor(Stat.HEATING, null, Vector2i.ZERO), 1.0, "temperate")
	check_near(modifiers.get_factor(Stat.HEATING), 1.0, "nowhere")
	check_near(modifiers.get_sum(Stat.YIELD, null, Vector2i(3, -2)), 3.0, "by the mountain")
	check_near(modifiers.get_sum(Stat.YIELD, null, Vector2i(0, 2)), 0.0, "elsewhere")


func test_the_strongest_landmark_counts() -> void:
	for amount: float in [0.2, 0.5]:
		var landmark := LandmarkDef.new()
		landmark.reach = 3
		landmark.modifiers = [TestData.modifier(Stat.WORK_SPEED, amount)]
		game.with_landmark(Vector2i(roundi(amount * 10), 0), landmark)
	_start()
	check_near(modifiers.get_factor(Stat.WORK_SPEED, null, Vector2i(3, 0)), 1.5, "both in reach")
	check_near(modifiers.get_factor(Stat.WORK_SPEED, null, Vector2i(-1, 0)), 1.2, "one in reach")
	check_near(modifiers.get_factor(Stat.WORK_SPEED, null, Vector2i(-5, 0)), 1.0, "none in reach")


func _start() -> void:
	modifiers = game.start().settlement.modifiers


func _get_speed(id: StringName) -> float:
	return modifiers.get_factor(Stat.WORK_SPEED, game.data.building(id))
