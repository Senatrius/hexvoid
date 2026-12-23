class_name TileDef extends DataDef

@export_group("Allowed terrain")
@export var allowed_ground: Array[TerrainMap.Ground]
@export var allowed_soil: Array[TerrainMap.Soil]
@export var allowed_climate: Array[TerrainMap.Climate]

@export var cost: Dictionary[ResourceDef, float]
@export var cost_growth := 1.25
