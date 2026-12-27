class_name Fight extends RefCounted
## Explorers against the guards of a place. Runs by itself and without any luck: the
## stronger side wins, and the more certainly, the stronger it is.
##
## The player can help with two moves. The guards strike a heavy blow now and then;
## shields held up in time stop it, and right after that they are off balance, so a
## strike counts double. Used well, that wins fights that are close.

enum Odds { SURE, CLOSE, HOPELESS }

## Of the guards' strength, what the party needs at least to win with good moves.
const CLOSE_SHARE := 0.8
## Makes up for their heavy blows, so with equal strength the party just about wins.
const GUARD_POWER := 0.87

## Always the same steps, so a fight goes the same way however fast the game runs.
const STEP := 0.05
## Share of its health that equal opponents take from each other in a second.
const PACE := 0.05
const BLOW_EVERY := 6.0
## How long before a heavy blow one can see it coming.
const BLOW_WARNING := 1.5
const BLOW_DAMAGE := 0.12
const SHIELD_SECONDS := 1.2
const SHIELD_COOLDOWN := 4.0
const OFF_BALANCE_SECONDS := 2.0
const STRIKE_COOLDOWN := 5.0
const STRIKE_DAMAGE := 0.06

var party_strength: float
var guard_strength: float
## From 1.0 down to 0.0.
var party_health := 1.0
var guard_health := 1.0
var seconds_to_blow := BLOW_EVERY
var shield_left := 0.0
var shield_cooldown := 0.0
var strike_cooldown := 0.0
var off_balance_left := 0.0

# Time that doesn't fill a whole step yet.
var _rest := 0.0


func _init(of_party: float, of_guards: float) -> void:
	party_strength = of_party
	guard_strength = of_guards


## How it would end without anyone helping, or whether helping could turn it.
static func get_odds(of_party: float, of_guards: float) -> Odds:
	var fight := Fight.new(of_party, of_guards)
	while not fight.is_over():
		fight.tick(1.0)
	if fight.is_won():
		return Odds.SURE
	return Odds.CLOSE if of_party >= of_guards * CLOSE_SHARE else Odds.HOPELESS


func is_over() -> bool:
	return party_health <= 0.0 or guard_health <= 0.0


## Whoever gives up last, wins. If both fall at once, nobody has won.
func is_won() -> bool:
	return guard_health <= 0.0 and party_health > 0.0


func is_blow_coming() -> bool:
	return seconds_to_blow <= BLOW_WARNING


## Goes on and returns how much of the time was left once it was over.
func tick(delta: float) -> float:
	_rest += delta
	while _rest >= STEP and not is_over():
		_rest -= STEP
		_step()
	return _rest if is_over() else 0.0


func can_raise_shields() -> bool:
	return shield_cooldown <= 0.0 and not is_over()


func raise_shields() -> bool:
	if not can_raise_shields():
		return false
	shield_left = SHIELD_SECONDS
	shield_cooldown = SHIELD_COOLDOWN
	return true


func can_strike() -> bool:
	return strike_cooldown <= 0.0 and not is_over()


func strike() -> bool:
	if not can_strike():
		return false
	guard_health -= STRIKE_DAMAGE * _get_ratio() * party_health \
			* (2.0 if off_balance_left > 0.0 else 1.0)
	strike_cooldown = STRIKE_COOLDOWN
	return true


func to_save_data() -> Dictionary:
	return {"party_strength": party_strength, "guard_strength": guard_strength,
			"party_health": party_health, "guard_health": guard_health,
			"seconds_to_blow": seconds_to_blow}


static func from_save_data(data: Dictionary) -> Fight:
	var fight := Fight.new(data.party_strength, data.guard_strength)
	fight.party_health = data.party_health
	fight.guard_health = data.guard_health
	fight.seconds_to_blow = data.seconds_to_blow
	return fight


func _get_ratio() -> float:
	return party_strength / (guard_strength * GUARD_POWER)


# Everyone does as much damage as they are strong, and less the more they are hurt.
func _step() -> void:
	var by_guards := guard_health / _get_ratio()
	var by_party := party_health * _get_ratio()
	party_health -= PACE * STEP * by_guards
	guard_health -= PACE * STEP * by_party
	seconds_to_blow -= STEP
	if seconds_to_blow <= 0.0:
		if shield_left > 0.0:
			off_balance_left = OFF_BALANCE_SECONDS
		else:
			party_health -= BLOW_DAMAGE * by_guards
		seconds_to_blow = BLOW_EVERY
	shield_left = maxf(shield_left - STEP, 0.0)
	shield_cooldown = maxf(shield_cooldown - STEP, 0.0)
	strike_cooldown = maxf(strike_cooldown - STEP, 0.0)
	off_balance_left = maxf(off_balance_left - STEP, 0.0)
