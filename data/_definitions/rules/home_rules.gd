class_name HomeRules extends Resource

## Minutes of upkeep that crafts have to leave in stock.
@export_range(0.0, 60.0, 0.5, "or_greater") var reserve_minutes := 1.0
## Times the normal fuel, by climate. Those not listed burn the normal amount.
@export var climate_heating: Dictionary[TerrainMap.Climate, float] = {}
## However many neighbours, homes always burn this share.
@export_range(0.0, 1.0, 0.05) var least_heating_share := 0.3
