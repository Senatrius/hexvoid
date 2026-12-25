class_name Wish extends RefCounted
## Something the simulated player would like to buy next.

## Stays the same between looks, so the log can tell first from later ones.
var id: String
var cost: Dictionary[ResourceDef, float] = {}
## How much it matters compared with other wishes. Twice as much is worth waiting
## twice as long for.
var value := 1.0
## func() -> bool: buys it, or returns false if that turned out to be impossible.
var buy: Callable


func _init(wish_id: String, price: Dictionary[ResourceDef, float], worth: float,
		action: Callable) -> void:
	id = wish_id
	cost = price
	value = worth
	buy = action
