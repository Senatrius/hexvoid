class_name TravellerDefinition
extends Resource
## A kind of traveller who visits the settlement for a while with an offer. A
## new kind is a file like this, listed in farm_balance.tres; a new kind of
## offer also needs code in TravellerVisits.

enum Kind {
	## Joins as a worker, for food.
	WORKER,
	## Sells goods the settlement already knows, for food.
	SELLER,
	## Takes some of what the camp has most of, gives what it has least of.
	TRADER,
	## For food and wood, shows the nearest hidden ruin or landmark.
	GUIDE,
}

## Identifies this in save files, so never change it once players have saves.
@export var id: StringName
@export var display_name := ""
## What the traveller says on arrival.
@export_multiline var greeting := ""
@export var kind := Kind.WORKER
## How often this kind comes compared to the others.
@export_range(0.0, 100.0, 0.1) var weight := 1.0
## Times the usual price: a worker's price, the worth of goods sold, or for a
## trader what the goods taken are worth against those given.
@export_range(0.0, 10.0, 0.05) var price_factor := 1.0
## Seller: share of the goods' cap on offer. Trader: share of the stock taken.
## Guide: share of the food and wood caps asked for.
@export_range(0.0, 1.0, 0.01) var amount_share := 0.2
