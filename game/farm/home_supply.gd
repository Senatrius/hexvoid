class_name HomeSupply
extends RefCounted
## Takes what all homes need from the stock and remembers how well that went.
## Used while playing and for the time the game was closed.

## How quickly the supply follows a shortage, so workers don't jump between
## slow and fast with every single delivery.
const ADAPT_SECONDS := 20.0

# Parts of a unit that are used up but not taken from the stock yet.
var _due: Dictionary = {}
var _shares: Dictionary = {}


## The part of what is needed that was there lately, from 0.0 to 1.0.
func get_share(ingredient: Variant) -> float:
	return _shares.get(ingredient, 1.0)


## [param get_stock] gets an ingredient and [param take] an ingredient and an
## amount. What is missing is forgotten, so a shortage never leaves a debt.
func consume(needs_per_minute: Dictionary, seconds: float, get_stock: Callable,
		take: Callable) -> void:
	for ingredient: Variant in _shares.keys():
		if not needs_per_minute.has(ingredient):
			_shares.erase(ingredient)
			_due.erase(ingredient)
	for ingredient: Variant in needs_per_minute:
		var per_second: float = needs_per_minute[ingredient] / 60.0
		var due: float = _due.get(ingredient, 0.0) + per_second * seconds
		var needed := floori(due)
		_due[ingredient] = due - needed
		if needed == 0:
			continue
		# Stocks worked out with fractions can end a hair below zero.
		var taken := clampi(floori(get_stock.call(ingredient)), 0, needed)
		if taken > 0:
			take.call(ingredient, taken)
		var seconds_covered := needed / per_second
		_shares[ingredient] = lerpf(get_share(ingredient), float(taken) / needed,
				1.0 - exp(-seconds_covered / ADAPT_SECONDS))


## [param get_id] turns an ingredient into its id.
func to_save_data(get_id: Callable) -> Dictionary:
	var data := {}
	for ingredient: Variant in _due:
		data[get_id.call(ingredient)] = {
			"due": _due[ingredient], "share": get_share(ingredient)}
	return data


## [param find] turns an id into its ingredient, or null.
func load_save_data(data: Dictionary, find: Callable) -> void:
	for id: String in data:
		var ingredient: Variant = find.call(StringName(id))
		if ingredient != null:
			_due[ingredient] = data[id].due
			_shares[ingredient] = data[id].share
