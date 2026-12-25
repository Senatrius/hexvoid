class_name CostText extends RefCounted
## Writes amounts and prices the way every panel shows them.

const SUFFIXES: Array[String] = ["", "K", "M", "B", "T"]


## 9999 stays as it is, 12345 becomes 12.3K. Rounds down, so a stock never looks
## larger than it is.
static func amount(value: float) -> String:
	value = floorf(value + Stockpile.CLOSE_ENOUGH)
	if value < 10_000.0:
		return str(int(value))
	var step := 0
	while value >= 1000.0 and step < SUFFIXES.size() - 1:
		value /= 1000.0
		step += 1
	var decimals := 2 if value < 10.0 else 1 if value < 100.0 else 0
	var factor := pow(10.0, decimals)
	return "%.*f" % [decimals, floorf(value * factor) / factor] + SUFFIXES[step]


## "120 grain, 40 wood". An amount stays on the same line as its name.
static func cost(amounts: Dictionary[ResourceDef, float]) -> String:
	return _join(amounts, amount)


## Like a cost, but small amounts keep a decimal: "0.5 meat per minute".
static func per_minute(amounts: Dictionary[ResourceDef, float]) -> String:
	if amounts.is_empty():
		return "nothing"
	return _join(amounts, func(value: float) -> String:
		return amount(roundf(value)) if value >= 10.0 \
				else str(snappedf(value, 0.1)).trim_suffix(".0")) + " per minute"


static func resource_name(resource: ResourceDef) -> String:
	return resource.display_name.to_lower()


## 0.125 becomes "12.5".
static func percent(share: float) -> String:
	return str(snappedf(share * 100.0, 0.1)).trim_suffix(".0")


static func _join(amounts: Dictionary[ResourceDef, float], write: Callable) -> String:
	var parts := PackedStringArray()
	for resource in amounts:
		parts.append(("%s %s" % [write.call(amounts[resource]), resource_name(resource)])
				.replace(" ", "\u00a0"))
	return ", ".join(parts)
