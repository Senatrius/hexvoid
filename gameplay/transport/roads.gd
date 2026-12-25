class_name Roads extends RefCounted
## Roads aren't built: every trip wears the hexes it crosses, worn hexes become
## road, and roads nobody uses fade back. Finding ways is up to [Ways].

## Hexes became road or stopped being road.
signal changed

## How often roads nobody uses are checked for fading.
const FADING_SECONDS := 5.0

## Seconds this settlement has run, by which wear fades.
var clock := 0.0
## Set of hexes worn enough to count as road.
var roads: Dictionary[Vector2i, bool] = {}
## Roads that are there whatever the traffic, such as an old road.
var lasting_roads: Dictionary[Vector2i, bool] = {}

# Wear when it was last added to, and when that was. Faded when read.
var _wear: Dictionary[Vector2i, float] = {}
var _worn_at: Dictionary[Vector2i, float] = {}
var _rules: TransportRules
var _seconds_since_fading := 0.0


func _init(lasting: Array[Vector2i], rules: TransportRules) -> void:
	_rules = rules
	for hex in lasting:
		lasting_roads[hex] = true
		roads[hex] = true


func tick(delta: float) -> void:
	clock += delta
	_seconds_since_fading += delta
	if _seconds_since_fading >= FADING_SECONDS:
		_seconds_since_fading = 0.0
		fade_unused_roads()


func get_wear(hex: Vector2i) -> float:
	if not _wear.has(hex):
		return 0.0
	return _wear[hex] * exp(-(clock - _worn_at[hex]) / _get_fade_seconds())


## One carrier walked over [param hexes].
func wear(hexes: Array[Vector2i]) -> void:
	var has_changed := false
	for hex in hexes:
		_set_wear(hex, get_wear(hex) + 1.0)
		if not roads.has(hex) and _wear[hex] >= _rules.road_wear:
			roads[hex] = true
			has_changed = true
	if has_changed:
		changed.emit()


## Turns roads nobody walks any more back into land. Cheap enough to call often.
func fade_unused_roads() -> void:
	var faded := roads.keys().filter(func(hex: Vector2i) -> bool:
		return get_wear(hex) < _rules.road_wear and not lasting_roads.has(hex))
	for hex: Vector2i in faded:
		roads.erase(hex)
	if not faded.is_empty():
		changed.emit()


## For time away: adds the roads that this traffic would have worn by the end.
func pave(passes_per_second: Dictionary[Vector2i, float], seconds: float) -> void:
	var settled := get_settled_wear(passes_per_second, seconds)
	for hex in settled:
		if settled[hex] >= _rules.road_wear:
			roads[hex] = true
	changed.emit()


## For time away: [param passes_per_second] says how often each hex is walked
## over. Wear moves towards where that traffic would keep it.
func settle(passes_per_second: Dictionary[Vector2i, float], seconds: float) -> void:
	var settled := get_settled_wear(passes_per_second, seconds)
	clock += seconds
	roads.clear()
	roads.merge(lasting_roads)
	for hex in settled:
		_set_wear(hex, settled[hex])
		if settled[hex] >= _rules.road_wear:
			roads[hex] = true
	changed.emit()


## The wear [method settle] would leave, without changing anything.
func get_settled_wear(passes_per_second: Dictionary[Vector2i, float],
		seconds: float) -> Dictionary[Vector2i, float]:
	var fade := exp(-seconds / _get_fade_seconds())
	var result: Dictionary[Vector2i, float] = {}
	for hex in _wear:
		result[hex] = get_wear(hex) * fade
	for hex in passes_per_second:
		var steady := passes_per_second[hex] * _get_fade_seconds()
		result[hex] = steady + (result.get(hex, 0.0) - steady) * fade
	return result


func to_save_data() -> Dictionary:
	var wear_data := {}
	for hex in _wear:
		var amount := get_wear(hex)
		# Wear this low can never make a road again.
		if amount > 0.01:
			wear_data[hex] = amount
	return {"clock": clock, "wear": wear_data, "roads": roads.keys()}


func load_save_data(data: Dictionary) -> void:
	clock = data.get("clock", 0.0)
	var wear_data: Dictionary = data.get("wear", {})
	for hex: Vector2i in wear_data:
		_set_wear(hex, wear_data[hex])
	for hex: Vector2i in data.get("roads", []):
		roads[hex] = true


func _set_wear(hex: Vector2i, amount: float) -> void:
	_wear[hex] = amount
	_worn_at[hex] = clock


func _get_fade_seconds() -> float:
	return _rules.road_fade_minutes * 60.0
