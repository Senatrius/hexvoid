class_name Blessing extends RefCounted
## A bonus that ends after a while. Not saved: it ends when the game closes.

const ID := &"blessing"

var amount := 0.0
var seconds_left := 0.0

var _modifiers: Modifiers


func _init(modifiers: Modifiers) -> void:
	_modifiers = modifiers


func is_active() -> bool:
	return seconds_left > 0.0


## Replaces any earlier one.
func start(speed: float, seconds: float) -> void:
	amount = speed
	seconds_left = seconds
	var modifier := ModifierDef.new()
	modifier.stat = ModifierDef.Stat.WORK_SPEED
	modifier.amount = speed
	_modifiers.set_source(Modifiers.Source.BLESSING, ID, [modifier])


func tick(delta: float) -> void:
	if is_active():
		seconds_left -= delta
		if seconds_left <= 0.0:
			end()


func end() -> void:
	amount = 0.0
	seconds_left = 0.0
	_modifiers.set_source(Modifiers.Source.BLESSING, ID, [], 0)
