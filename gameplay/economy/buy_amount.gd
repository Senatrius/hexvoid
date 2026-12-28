class_name BuyAmount extends RefCounted
## How much one press buys of something with levels: a number of levels, as many
## as there is stock for, or as many as fit in a share of the stock.

## What a press would buy.
class Plan:
	var levels := 0
	var cost: Dictionary[ResourceDef, float] = {}

## One press never buys more levels than this, so it always ends quickly.
const MAX_LEVELS_AT_ONCE := 10000

## 0 means no limit.
var max_levels := 1
## The most of each stock that may be spent, from 0.0 to 1.0.
var stock_share := 1.0


static func levels(count: int) -> BuyAmount:
	var amount := BuyAmount.new()
	amount.max_levels = count
	return amount


static func as_many_as_possible() -> BuyAmount:
	return levels(0)


static func share_of_stock(share: float) -> BuyAmount:
	var amount := levels(0)
	amount.stock_share = clampf(share, 0.0, 1.0)
	return amount


## Adds up level after level for as long as they fit. [param get_cost_at] gives
## the price of the level after a given one. A [param last_level] of 0 means there
## is none.
func plan(level: int, last_level: int, get_cost_at: Callable, stock: Stockpile) -> Plan:
	var result := Plan.new()
	while result.levels < MAX_LEVELS_AT_ONCE \
			and (max_levels == 0 or result.levels < max_levels) \
			and (last_level == 0 or level + result.levels < last_level):
		var next: Dictionary[ResourceDef, float] = get_cost_at.call(level + result.levels)
		if next.is_empty() or not fits(result.cost, next, stock):
			break
		Amounts.add_all(result.cost, next)
		result.levels += 1
	return result


## Whether [param next] can be paid on top of what is planned [param so_far].
func fits(so_far: Dictionary[ResourceDef, float], next: Dictionary[ResourceDef, float],
		stock: Stockpile) -> bool:
	for resource in next:
		var spent: float = so_far.get(resource, 0.0) + next[resource]
		if spent > stock.get_amount(resource.id) * stock_share + Stockpile.CLOSE_ENOUGH:
			return false
	return true
