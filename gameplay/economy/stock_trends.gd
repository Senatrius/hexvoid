class_name StockTrends extends RefCounted
## How fast each stock really rises or falls, measured over the last few minutes.
## Leaves out what the player spends and what only comes now and then, because that
## says nothing about how it goes on.

const SAMPLE_SECONDS := 10.0
## Older samples are dropped, so changes show after a while.
const MOST_SAMPLES := 30
## Carriers come in turns, so a shorter time says little.
const FEWEST_SAMPLES := 12

var _storage: CampStorage
# What each stock would be without anything that is left out.
var _samples: Array[Dictionary] = []
var _per_minute: Dictionary[StringName, float] = {}
var _seconds_since_sample := 0.0


func _init(storage: CampStorage, workforce: Workforce) -> void:
	_storage = storage
	workforce.assigned.connect(forget)


func tick(delta: float) -> void:
	_seconds_since_sample += delta
	if _seconds_since_sample < SAMPLE_SECONDS - Stockpile.CLOSE_ENOUGH:
		return
	_seconds_since_sample = 0.0
	_samples.append(get_steady_stocks())
	if _samples.size() > MOST_SAMPLES:
		_samples.pop_front()
	if _samples.size() >= FEWEST_SAMPLES:
		_measure()


## Per minute, below 0.0 if it falls. 0.0 as long as nothing is known.
func get_per_minute(resource: ResourceDef) -> float:
	return _per_minute.get(resource.id, 0.0)


## Starts anew and says nothing until then. For when people start to work elsewhere.
func forget() -> void:
	_per_minute.clear()
	start_again()


## Measures from now on, but goes by the old numbers until then. For time away,
## which changes the stocks at once.
func start_again() -> void:
	_samples.clear()
	_seconds_since_sample = 0.0


## Goes by how the stocks changed over a longer time that was worked out at once.
## [param before] is what [method get_steady_stocks] gave at its start.
func learn(before: Dictionary, seconds: float) -> void:
	var now := get_steady_stocks()
	for id: StringName in now:
		_per_minute[id] = (now[id] - before.get(id, 0.0)) * 60.0 / seconds


## What each stock would be without anything that is left out.
func get_steady_stocks() -> Dictionary:
	var stocks := {}
	for id in _storage.resources:
		stocks[id] = _storage.resources[id] - _storage.left_out.get(id, 0.0)
	return stocks


func to_save_data() -> Dictionary:
	return {"per_minute": Dictionary(_per_minute)}


func load_save_data(data: Dictionary) -> void:
	_per_minute.assign(data.get("per_minute", {}))


func _measure() -> void:
	var first: Dictionary = _samples.front()
	var last: Dictionary = _samples.back()
	var minutes := (_samples.size() - 1) * SAMPLE_SECONDS / 60.0
	for id: StringName in last:
		_per_minute[id] = (last[id] - first.get(id, 0.0)) / minutes
