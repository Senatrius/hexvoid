class_name DiscoveryDef extends DataDef
## Something the whole world learns once and for all. Whatever names it in
## [member DataDef.discovery_req] can't be used before, other discoveries included.

## Something that has to stand on the map before the discovery can be made.
enum Place { ANYWHERE, HOME_IN_COLD, FIELD_IN_HOT, FIELD_BY_MOUNTAIN, MINE_ON_LANDMARK }

## Its spot on the discovery grid, around the camp at (0, 0). It shows once
## something next to it is made.
@export var hex := Vector2i.ZERO
@export var cost: Dictionary[ResourceDef, float] = {}
## Known from the start.
@export var is_given := false
@export var needs_place := Place.ANYWHERE
## For MINE_ON_LANDMARK: the id of the landmark the mine has to stand on.
@export var landmark_id: StringName
## A great project that has to be finished first.
@export var needs_project: ProjectDef
## How many stages of it are enough. 0 means all of them.
@export_range(0, 20) var needs_stages := 0
@export var modifiers: Array[ModifierDef] = []
