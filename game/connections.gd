class_name Connections extends RefCounted
## Signals something listens to for a while, such as those of the settlement on
## screen. Let go of all of them before listening to another one.

var _signals: Array[Signal] = []
var _callables: Array[Callable] = []


func add(to: Signal, callable: Callable) -> void:
	to.connect(callable)
	_signals.append(to)
	_callables.append(callable)


func clear() -> void:
	for i in _signals.size():
		# Whatever sent it may be gone by now.
		if is_instance_valid(_signals[i].get_object()) \
				and _signals[i].is_connected(_callables[i]):
			_signals[i].disconnect(_callables[i])
	_signals.clear()
	_callables.clear()
