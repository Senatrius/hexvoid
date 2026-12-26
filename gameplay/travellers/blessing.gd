class_name Blessing extends RefCounted
## A bonus that ends after a while. Not saved: it ends when the game closes.

const ID := &"blessing"

var amount := 0.0
var seconds_left := 0.0

var _bonuses: Bonuses


func _init(bonuses: Bonuses) -> void:
	_bonuses = bonuses


func is_active() -> bool:
	return seconds_left > 0.0


## Replaces any earlier one.
func start(speed: float, seconds: float) -> void:
	amount = speed
	seconds_left = seconds
	var modifier := ModifierDef.new()
	modifier.stat = ModifierDef.Stat.WORK_SPEED
	modifier.amount = speed
	_bonuses.set_source(Bonuses.Source.BLESSING, ID, [modifier])


func tick(delta: float) -> void:
	if is_active():
		seconds_left -= delta
		if seconds_left <= 0.0:
			end()


func end() -> void:
	amount = 0.0
	seconds_left = 0.0
	_bonuses.set_source(Bonuses.Source.BLESSING, ID, [], 0)
