class_name DelveDef extends PlaceDef
## A place that goes down floor by floor, without an end. Every floor has somebody on
## it. Goods are what one floor holds.

## Saved in data files as numbers, so only add new ones at the end.
enum Look { MINE, ICE, TOMB, RUINS }

@export var look := Look.MINE

@export_group("Floors")
@export_range(0.1, 100.0, 0.1) var minutes_per_floor := 4.0
## Strength on the first floor, in unarmed explorers, and how many times stronger
## they are on every further one.
@export_range(0.1, 1000.0, 0.1) var strength := 8.0
@export_range(1.0, 2.0, 0.01) var strength_growth := 1.17
## One of these is on every usual floor, in turn.
@export var guards: Array[GuardDef] = []
## The last of so many floors has a stronger one, and room for a camp behind it.
@export_range(2, 50) var guardian_every := 5
@export var guardians: Array[GuardDef] = []

@export_group("Preparation")
## Everyone uses up so much of it on every floor.
@export var supply: ResourceDef
@export_range(0.0, 1000.0, 0.5) var supply_per_floor := 1.0
## How strong they are without it, compared to with it.
@export_range(0.1, 1.0, 0.05) var strength_without := 0.75
## For the first camp. Every further one costs as much more again.
@export var camp_cost: Dictionary[ResourceDef, float] = {}

@export_group("Treasures")
@export var treasures: Array[TreasureDef] = []
## How much one floor brings of another copy of a treasure the player has already, and
## how much more every floor further down.
@export_range(0.0, 1.0, 0.001) var find_share := 0.02
@export_range(0.0, 1.0, 0.001) var find_share_growth := 0.008
## Every guardian gives a new kind. This many copies once there are no more.
@export_range(1, 50) var guardian_finds := 3


func is_guardian_on(floor_number: int) -> bool:
	return floor_number % guardian_every == 0


func get_guard(floor_number: int, is_guardian: bool) -> GuardDef:
	if is_guardian:
		return guardians[(floori(float(floor_number) / guardian_every) - 1) % guardians.size()]
	return guards[(floor_number - 1) % guards.size()]


func get_strength(floor_number: int, is_guardian: bool) -> float:
	return roundf(strength * pow(strength_growth, floor_number - 1)
			* get_guard(floor_number, is_guardian).strength)


func get_find_share(floor_number: int) -> float:
	return find_share + find_share_growth * floor_number


func get_camp_cost(camps: int) -> Dictionary[ResourceDef, float]:
	return Amounts.times(camp_cost, camps + 1)
