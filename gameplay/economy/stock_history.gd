class_name StockHistory extends RefCounted
## What happened to every stock of a settlement over time, for charts. Several spans of
## time at once: the longer one is, the further apart its points are. Time away counts
## too.

enum Line {
	STOCK, ## What was there.
	COMES_IN, ## Per minute. What didn't fit into the stores isn't counted.
	USED, ## Per minute, without what the player spent.
}


class Span:
	var seconds_per_point: float
	var most_points: int
	## How many there are so far.
	var count := 0
	# One line of points for each [enum Line], by resource.
	var _lines: Dictionary[StringName, Array] = {}
	var _elapsed := 0.0
	# Totals at the last point.
	var _came: Dictionary[StringName, float] = {}
	var _used: Dictionary[StringName, float] = {}

	func _init(seconds: float, points: int) -> void:
		seconds_per_point = seconds
		most_points = points

	func get_line(id: StringName, line: Line) -> PackedFloat32Array:
		return _lines[id][line] if _lines.has(id) else PackedFloat32Array()

	func start(storage: CampStorage) -> void:
		_came = storage.came.duplicate()
		_used = storage.used.duplicate()

	func tick(storage: CampStorage, delta: float) -> void:
		_elapsed += delta
		# Steps of time away can be longer than one point. That is one point then.
		if _elapsed < seconds_per_point - Stockpile.CLOSE_ENOUGH:
			return
		var minutes := _elapsed / 60.0
		_elapsed = 0.0
		count = mini(count + 1, most_points)
		for id in storage.resources:
			if not _lines.has(id):
				_lines[id] = [_make_empty(), _make_empty(), _make_empty()]
			_add(id, Line.STOCK, storage.resources[id])
			_add(id, Line.COMES_IN,
					(storage.came.get(id, 0.0) - _came.get(id, 0.0)) / minutes)
			_add(id, Line.USED, (storage.used.get(id, 0.0) - _used.get(id, 0.0)) / minutes)
		start(storage)

	# Lines change on their own copy, so they have to be put back.
	func _add(id: StringName, line: Line, value: float) -> void:
		var points: PackedFloat32Array = _lines[id][line]
		points.append(value)
		if points.size() > count:
			points = points.slice(points.size() - count)
		_lines[id][line] = points

	# Goods that are new here have been at nothing until now.
	func _make_empty() -> PackedFloat32Array:
		var points := PackedFloat32Array()
		points.resize(count - 1)
		return points

	# As text, because thousands of single numbers would make saves much larger.
	func to_save_data() -> Dictionary:
		var lines := {}
		for id in _lines:
			lines[id] = _lines[id].map(func(points: PackedFloat32Array) -> String:
				return Marshalls.raw_to_base64(points.to_byte_array()))
		return {"count": count, "elapsed": _elapsed, "lines": lines}

	func load_save_data(data: Dictionary) -> void:
		count = int(data.count)
		_elapsed = data.elapsed
		for id: StringName in data.lines:
			_lines[id] = data.lines[id].map(func(points: String) -> PackedFloat32Array:
				return Marshalls.base64_to_raw(points).to_float32_array())


## Points that are averaged for what happens now.
const RECENT_POINTS := 5

## The shortest first: an hour, a day and two weeks.
var spans: Array[Span] = [Span.new(60.0, 60), Span.new(1800.0, 48), Span.new(21600.0, 56)]

var _storage: CampStorage


func _init(storage: CampStorage) -> void:
	_storage = storage


func tick(delta: float) -> void:
	for each in spans:
		each.tick(_storage, delta)


## Over the last few minutes. 0.0 in the very first one.
func get_recent(resource: ResourceDef, line: Line) -> float:
	var points := spans[0].get_line(resource.id, line)
	var recent := points.slice(maxi(points.size() - RECENT_POINTS, 0))
	var total := 0.0
	for value in recent:
		total += value
	return total / maxi(recent.size(), 1)


func to_save_data() -> Dictionary:
	return {"spans": spans.map(func(each: Span) -> Dictionary: return each.to_save_data())}


func load_save_data(data: Dictionary) -> void:
	var saved: Array = data.get("spans", [])
	for i in mini(saved.size(), spans.size()):
		spans[i].load_save_data(saved[i])
	for each in spans:
		each.start(_storage)
