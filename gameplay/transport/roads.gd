class_name Roads extends RefCounted
## Roads aren't built: every trip wears the hexes it crosses, worn hexes become
## road, and roads nobody uses fade back. Finding ways is up to [Ways].
##
## Hexes decide how fast carriers walk. The steps between them are worn too, so the
## map only shows roads where someone really goes.

## Hexes or steps became road or stopped being road.
signal changed
## The same for hexes only, so carriers may walk differently now.
signal hexes_changed

## How often roads nobody uses are checked for fading.
const FADING_SECONDS := 5.0

## Seconds this settlement has run, by which wear fades.
var clock := 0.0
## Set of hexes worn enough to count as road.
var roads: Dictionary[Vector2i, bool] = {}
## Set of steps worn enough to show, by [method Traffic.get_step].
var steps: Dictionary[Vector4i, bool] = {}
## Roads that are there whatever the traffic, such as an old road.
var lasting_roads: Dictionary[Vector2i, bool] = {}

var _lasting_steps: Dictionary[Vector4i, bool] = {}
var _hex_wear: Wear
var _step_wear: Wear
var _rules: TransportRules
var _seconds_since_fading := 0.0


func _init(lasting: Array[Vector2i], rules: TransportRules) -> void:
	_rules = rules
	_hex_wear = Wear.new(rules.road_fade_minutes * 60.0)
	_step_wear = Wear.new(rules.road_fade_minutes * 60.0)
	for hex in lasting:
		lasting_roads[hex] = true
	for hex in lasting:
		for near in HexMath.neighbors(hex):
			if lasting_roads.has(near):
				_lasting_steps[Traffic.get_step(hex, near)] = true
	roads.merge(lasting_roads)
	steps.merge(_lasting_steps)


func tick(delta: float) -> void:
	clock += delta
	_seconds_since_fading += delta
	if _seconds_since_fading >= FADING_SECONDS:
		_seconds_since_fading = 0.0
		fade_unused_roads()


func get_wear(hex: Vector2i) -> float:
	return _hex_wear.get_amount(hex, clock)


## Carriers walked over [param traffic].
func wear(traffic: Traffic) -> void:
	var has_new_hexes := _wear_down(traffic.hexes, _hex_wear, roads)
	var has_new_steps := _wear_down(traffic.steps, _step_wear, steps)
	_tell(has_new_hexes, has_new_steps)


## Turns roads nobody walks any more back into land. Cheap enough to call often.
func fade_unused_roads() -> void:
	var has_lost_hexes := _fade(roads, _hex_wear, lasting_roads)
	var has_lost_steps := _fade(steps, _step_wear, _lasting_steps)
	_tell(has_lost_hexes, has_lost_steps)


## For time away: adds the roads that this traffic would have worn by the end.
## [param per_second] says how often everything is walked over.
func pave(per_second: Traffic, seconds: float) -> void:
	_add_worn(_hex_wear.get_settled(per_second.hexes, seconds, clock), roads)
	_add_worn(_step_wear.get_settled(per_second.steps, seconds, clock), steps)
	_tell(true, true)


## For time away: wear moves towards where this traffic would keep it.
func settle(per_second: Traffic, seconds: float) -> void:
	var hexes := _hex_wear.get_settled(per_second.hexes, seconds, clock)
	var walked := _step_wear.get_settled(per_second.steps, seconds, clock)
	clock += seconds
	_hex_wear.load_save_data(hexes, clock)
	_step_wear.load_save_data(walked, clock)
	roads.clear()
	roads.merge(lasting_roads)
	_add_worn(hexes, roads)
	steps.clear()
	steps.merge(_lasting_steps)
	_add_worn(walked, steps)
	_tell(true, true)


func to_save_data() -> Dictionary:
	return {"clock": clock, "wear": _hex_wear.to_save_data(clock), "roads": roads.keys(),
			"step_wear": _step_wear.to_save_data(clock), "steps": steps.keys()}


## Older saves don't know which steps were taken: those show again once walked.
func load_save_data(data: Dictionary) -> void:
	clock = data.get("clock", 0.0)
	_hex_wear.load_save_data(data.get("wear", {}), clock)
	_step_wear.load_save_data(data.get("step_wear", {}), clock)
	for hex: Vector2i in data.get("roads", []):
		roads[hex] = true
	for step: Vector4i in data.get("steps", []):
		steps[step] = true


func _tell(have_hexes_changed: bool, have_steps_changed: bool) -> void:
	if have_hexes_changed:
		hexes_changed.emit()
	if have_hexes_changed or have_steps_changed:
		changed.emit()


# --- The same for hexes and steps ---

# Whether something new became road.
func _wear_down(passes: Dictionary, wear_of: Wear, worn: Dictionary) -> bool:
	var has_new := false
	for place: Variant in passes:
		wear_of.add(place, passes[place], clock)
		if not worn.has(place) and wear_of.get_amount(place, clock) >= _rules.road_wear:
			worn[place] = true
			has_new = true
	return has_new


# Whether something stopped being road.
func _fade(worn: Dictionary, wear_of: Wear, lasting: Dictionary) -> bool:
	var faded := worn.keys().filter(func(place: Variant) -> bool:
		return wear_of.get_amount(place, clock) < _rules.road_wear and not lasting.has(place))
	for place: Variant in faded:
		worn.erase(place)
	return not faded.is_empty()


func _add_worn(amounts: Dictionary[Variant, float], worn: Dictionary) -> void:
	for place: Variant in amounts:
		if amounts[place] >= _rules.road_wear:
			worn[place] = true
