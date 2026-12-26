class_name SkyEventDef extends DataDef
## Something that happens in the sky now and then, once the settlement watches it.

enum Kind {
	## Crosses the map once. Clicking it in time gives the reward.
	CATCH,
	## Pieces come down around the camp. Clicking each gives the reward.
	SHOWER,
	## Changes how things work until it is over.
	LASTING,
}

@export var kind := Kind.CATCH
## How often it happens compared to the others.
@export_range(0.0, 100.0, 0.1) var weight := 1.0
@export_range(1.0, 3600.0, 1.0) var seconds := 15.0
## For CATCH and each piece of a SHOWER: share of what the camp can hold.
@export var reward: Dictionary[ResourceDef, float] = {}
## For a SHOWER.
@export var pieces := 6
## For LASTING.
@export var modifiers: Array[ModifierDef] = []
## Laid over the map while it lasts.
@export var sky_tint := Color(0.0, 0.0, 0.0, 0.0)
