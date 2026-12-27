class_name GameRules extends Resource
## Numbers that belong to no single thing in data/. Each system only gets its own.

## What every settlement starts with, at its center.
@export var camp: BuildingDef
@export var workers: WorkerRules
@export var homes: HomeRules
@export var buildings: BuildingRules
@export var storage: StorageRules
@export var transport: TransportRules
@export var exploration: ExplorationRules
@export var travellers: TravellerRules
@export var sky: SkyRules
@export var world: WorldRules
@export var trade: TradeRules
@export var explorers: ExplorerRules
@export var outposts: OutpostRules
## What the land itself gives everywhere, such as faster growth where it is watered.
@export var land_modifiers: Array[ModifierDef] = []
## Time away counts for at most this long.
@export_range(0.0, 1000.0, 0.5, "or_greater") var max_offline_hours := 12.0
