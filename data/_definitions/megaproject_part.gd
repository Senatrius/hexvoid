class_name MegaprojectPart extends Resource
## One part of a [MegaprojectDef] that stands in one place. All parts can be worked on
## at the same time.

@export var display_name := ""
## The region it is in, from where the player put the whole thing.
@export var offset := Vector2i.ZERO
@export var cost: Dictionary[ResourceDef, float] = {}
## What it gives everywhere as soon as it is done, before the rest is.
@export var modifiers: Array[ModifierDef] = []
