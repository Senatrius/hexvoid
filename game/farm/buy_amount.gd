class_name BuyAmount
extends RefCounted
## How much one press buys of something with levels: a number of levels, as
## many as there is stock for, or as many as fit in a share of the stock.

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
