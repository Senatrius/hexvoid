class_name TravellerDefinition
extends Resource
## A kind of traveller who visits the settlement for a while with an offer. Each
## visitor is one of the named people of the kind, and the settlement remembers
## how it treated them. A new kind is a file like this, listed in
## farm_balance.tres; a new kind of offer also needs code in TravellerVisits.

enum Kind {
	## Joins as a worker, for food.
	WORKER,
	## Sells goods the settlement already knows, for food.
	SELLER,
	## Takes some of what the camp has most of, gives what it has least of.
	TRADER,
	## For food and wood, shows the nearest hidden ruin or landmark.
	GUIDE,
	## Teaches knowledge, for food.
	TEACHER,
	## Buys some of what the camp has plenty of, for food.
	BUYER,
	## For food, every worker works amount faster for duration_minutes.
	BLESSING,
	## For food and tools, explores the nearest unexplored cave.
	PROSPECTOR,
}

## Identifies this in save files, so never change it once players have saves.
@export var id: StringName
@export var display_name := ""
## The people of this kind. Saves remember them by name, so only add names.
@export var names: PackedStringArray = []
## What the traveller says on a first visit; %s is the name.
@export_multiline var greeting := ""
## What a traveller who came before says; %s is the name.
@export_multiline var return_greeting := ""
@export var kind := Kind.WORKER
## How often this kind comes compared to the others.
@export_range(0.0, 100.0, 0.1) var weight := 1.0
## Times the usual price: a worker's price, the worth of goods sold or bought,
## or for a trader what the goods taken are worth against those given.
@export_range(0.0, 10.0, 0.05) var price_factor := 1.0
## Seller and teacher: share of the goods' cap on offer. Trader and buyer: share
## of the stock taken. Guide, prospector and blessing: share of the caps asked.
@export_range(0.0, 1.0, 0.01) var amount_share := 0.2
@export_group("Blessing")
## How much faster workers work, for a blessing.
@export_range(0.0, 2.0, 0.01) var amount := 0.1
@export_range(0.0, 120.0, 0.5) var duration_minutes := 5.0


## The greeting of [param person], who has visited [param visits] times before.
func greet(person: String, visits: int) -> String:
	var text := return_greeting if visits > 0 and not return_greeting.is_empty() else greeting
	return text % person if text.contains("%s") else text
