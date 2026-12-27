extends TestCase
## Fights: strength decides, and good moves only matter when it is close.


func test_the_stronger_side_wins_without_help() -> void:
	check(_fight(1.05, false).is_won(), "a bit stronger")
	check(not _fight(0.95, false).is_won(), "a bit weaker")
	check(_fight(2.0, false).party_health > _fight(1.2, false).party_health + 0.1,
			"and the stronger, the less it hurts")


func test_good_moves_win_what_is_close() -> void:
	check(_fight(Fight.CLOSE_SHARE, true).is_won(), "just strong enough")
	check(not _fight(Fight.CLOSE_SHARE - 0.1, true).is_won(), "but not against anybody")


func test_the_odds_say_what_will_happen() -> void:
	check_equal(Fight.get_odds(10.5, 10.0), Fight.Odds.SURE, "stronger")
	check_equal(Fight.get_odds(8.5, 10.0), Fight.Odds.CLOSE, "close")
	check_equal(Fight.get_odds(5.0, 10.0), Fight.Odds.HOPELESS, "far too weak")


func test_it_ends_the_same_however_fast_the_game_runs() -> void:
	var smooth := Fight.new(9.0, 10.0)
	for i in 100:
		smooth.tick(0.016)
	var choppy := Fight.new(9.0, 10.0)
	choppy.tick(1.6)
	check_near(smooth.party_health, choppy.party_health, "party")
	check_near(smooth.guard_health, choppy.guard_health, "guards")


func test_shields_stop_a_heavy_blow() -> void:
	var hit := Fight.new(10.0, 10.0)
	hit.tick(Fight.BLOW_EVERY - 0.5)
	check(hit.is_blow_coming(), "one can see it coming")
	var blocked := Fight.new(10.0, 10.0)
	blocked.tick(Fight.BLOW_EVERY - 0.5)
	check(blocked.raise_shields(), "up")
	check(not blocked.raise_shields(), "they can't stay up")
	for fight: Fight in [hit, blocked]:
		fight.tick(0.6)
	check(blocked.party_health > hit.party_health + 0.05, "it did not get through")
	check(blocked.off_balance_left > 0.0 and hit.off_balance_left <= 0.0, "off balance")
	var before := [hit.guard_health, blocked.guard_health]
	hit.strike()
	blocked.strike()
	check(before[1] - blocked.guard_health > 1.8 * (before[0] - hit.guard_health),
			"a strike counts double then")
	check(not blocked.strike(), "one at a time")


# Up to the end, with or without a player who watches closely.
func _fight(strength: float, is_played: bool) -> Fight:
	var fight := Fight.new(strength, 1.0)
	while not fight.is_over():
		if is_played and fight.seconds_to_blow < 0.5:
			fight.raise_shields()
		if is_played and fight.off_balance_left > 0.0:
			fight.strike()
		fight.tick(0.05)
	return fight
