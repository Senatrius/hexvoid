class_name ResourceDef extends DataDef

enum Method {HARVEST, PRODUCE}
enum Tags {FARM, FOOD, CONSTRUCTION, PRODUCTION, WOOD, ORE, STONE, FUEL}

@export var gain_method := Method.HARVEST
@export var storage_scale := 0.2
@export var tags: Array[Tags]
@export var occurance := 1.0
@export var is_mandatory := false
