class_name TravellerRules extends Resource

## Minutes of play after the first building of this kind until the first visit.
@export var first_minutes := 2.0
@export var comes_after: BuildingDef
@export var min_minutes := 3.0
@export var max_minutes := 6.0
@export var stay_minutes := 2.0
## What most travellers pay and ask for.
@export var currency: ResourceDef
@export var knowledge: ResourceDef
## What a prospector and a guide ask for besides the currency.
@export var prospector_wants: ResourceDef
@export var guide_wants: ResourceDef
