class_name CostText
extends RefCounted
## Writes amounts and prices the way every panel shows them.

const SUFFIXES: Array[String] = ["", "K", "M", "B", "T"]


## 9999 stays as it is, 12345 becomes 12.3K. Rounds down, so a stock never looks
## larger than it is.
static func amount(value: int) -> String:
	if value < 10_000:
		return str(value)
	var scaled := float(value)
	var step := 0
	while scaled >= 1000.0 and step < SUFFIXES.size() - 1:
		scaled /= 1000.0
		step += 1
	var decimals := 2 if scaled < 10.0 else 1 if scaled < 100.0 else 0
	var factor := pow(10.0, decimals)
	return "%.*f" % [decimals, floorf(scaled * factor) / factor] + SUFFIXES[step]


## Leaves out whatever is not needed. Amounts stay on the same line as names.
static func cost(food: int, wood: int,
		products: Dictionary[CraftBuildingDefinition, int] = {}) -> String:
	var parts := PackedStringArray()
	if food > 0:
		parts.append("%s\u00a0food" % amount(food))
	if wood > 0:
		parts.append("%s\u00a0wood" % amount(wood))
	for definition in products:
		parts.append("%s\u00a0%s" % [amount(products[definition]),
				definition.product_name.to_lower().replace(" ", "\u00a0")])
	return ", ".join(parts)
