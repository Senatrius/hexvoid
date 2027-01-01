class_name ExplorerRules extends Resource
## Those who travel into the unknown.

@export var discovery: DiscoveryDef
## Lets them go below the ground, see [Delves].
@export var delving_discovery: DiscoveryDef
@export_range(1, 50) var most_explorers := 10
## Days of food each of them carries. Harsh regions use up more than one.
@export_range(1, 500) var rations := 30
## What one ration is made of.
@export var ration_cost: Dictionary[ResourceDef, float] = {}
## For every ration a region takes.
@export_range(0.1, 100.0, 0.1) var minutes_per_ration := 2.0
## How much of all the goods in one place a single explorer can carry.
@export_range(0.01, 1.0, 0.01) var carry_share := 0.2
## How far to both sides they scout on their way.
@export_range(0, 10) var scouted_along_way := 1

@export_group("Fights")
## Strength of guards right next to home, in unarmed explorers, and how many times
## stronger they are with every region further away.
@export_range(0.1, 1000.0, 0.1) var guard_strength := 3.0
@export_range(1.0, 2.0, 0.01) var guard_growth := 1.2
## How much of their strength guards lose for good when they win with nothing left.
@export_range(0.0, 1.0, 0.05) var weakened_by := 0.4
## Share of their health explorers get back with every region they walk through.
@export_range(0.0, 1.0, 0.01) var healing := 0.1
