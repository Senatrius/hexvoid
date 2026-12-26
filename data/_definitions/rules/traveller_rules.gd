class_name TravellerRules extends Resource

## Minutes after the first market stands until the first visit.
@export var first_minutes := 1.0
@export var min_minutes := 3.0
@export var max_minutes := 6.0
@export var stay_minutes := 10.0
## What most travellers pay and ask for.
@export var currency: ResourceDef
@export var knowledge: ResourceDef
## What a prospector and a guide ask for besides the currency.
@export var prospector_wants: ResourceDef
@export var guide_wants: ResourceDef
