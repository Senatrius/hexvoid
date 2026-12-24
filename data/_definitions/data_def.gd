class_name DataDef extends Resource

@export var id: StringName
@export var display_name := ""
@export_multiline() var description := ""
@export var icon: Texture2D
@export var map_color := Color.WHITE
@export var map_symbol := ""
@export var discovery_req: Array[DiscoveryDef] = []
