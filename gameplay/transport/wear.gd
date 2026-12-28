class_name Wear extends RefCounted
## How much feet have worn places down. Wear fades by itself, so what was walked
## lately counts most. Places can be anything: [Roads] uses hexes and steps.

## Wear this low can never make a road again.
const FORGOTTEN := 0.01

# Wear when it was last added to, and when that was. Faded when read.
var _amounts: Dictionary[Variant, float] = {}
var _worn_at: Dictionary[Variant, float] = {}
var _fade_seconds: float


func _init(fade_seconds: float) -> void:
	_fade_seconds = fade_seconds


## [param now] is in seconds, on a clock that never goes back.
func get_amount(place: Variant, now: float) -> float:
	if not _amounts.has(place):
		return 0.0
	return _amounts[place] * exp(-(now - _worn_at[place]) / _fade_seconds)


func add(place: Variant, amount: float, now: float) -> void:
	set_amount(place, get_amount(place, now) + amount, now)


func set_amount(place: Variant, amount: float, now: float) -> void:
	_amounts[place] = amount
	_worn_at[place] = now


## The wear after [param seconds] more, if every place in [param per_second] is
## walked over that often. It moves towards where that traffic would keep it.
func get_settled(per_second: Dictionary, seconds: float, now: float) -> Dictionary[Variant, float]:
	var fade := exp(-seconds / _fade_seconds)
	var result: Dictionary[Variant, float] = {}
	for place: Variant in _amounts:
		result[place] = get_amount(place, now) * fade
	for place: Variant in per_second:
		var steady: float = per_second[place] * _fade_seconds
		result[place] = steady + (result.get(place, 0.0) - steady) * fade
	return result


func to_save_data(now: float) -> Dictionary:
	var data := {}
	for place: Variant in _amounts:
		var amount := get_amount(place, now)
		if amount > FORGOTTEN:
			data[place] = amount
	return data


func load_save_data(data: Dictionary, now: float) -> void:
	for place: Variant in data:
		set_amount(place, data[place], now)
