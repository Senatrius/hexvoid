class_name Prices extends RefCounted
## What building, rebuilding and planting costs now.

var _buildings: Buildings
var _land: Land
var _modifiers: Modifiers


func _init(buildings: Buildings, land: Land, modifiers: Modifiers) -> void:
	_buildings = buildings
	_land = land
	_modifiers = modifiers


## The price of the next building of a kind. The place only matters for discounts,
## so it can be left out.
func get_building_cost(definition: BuildingDef,
		hex := RegionMap.NOWHERE) -> Dictionary[ResourceDef, float]:
	return _get_cost(definition, _buildings.count(definition), hex)


## For one that grows in place: what the level after [param level] costs, which is what
## one more building of its kind would.
func get_growth_cost(building: BuildingInstance, level: int) -> Dictionary[ResourceDef, float]:
	return _get_cost(building.definition, level + 1, building.position)


# With [param owned] of them there already.
func _get_cost(definition: BuildingDef, owned: int,
		hex: Vector2i) -> Dictionary[ResourceDef, float]:
	var cost := definition.cost
	var steps := owned
	if not definition.first_cost.is_empty():
		cost = definition.first_cost if owned == 0 else definition.cost
		steps = maxi(owned - 1, 0)
	cost = Amounts.times(cost, pow(definition.cost_growth, steps))
	for resource in cost:
		if resource.tags.has(ResourceDef.Tags.WOOD):
			cost[resource] /= 1.0 + _modifiers.get_sum(ModifierDef.Stat.BUILDING_WOOD)
	for later in definition.later_costs:
		Amounts.add(cost, later.resource, later.get_amount(owned))
	return _discounted(cost, definition, hex)


## The price follows the average number of tiles per building that gathers them, so
## crowding one is expensive.
func get_tile_cost(tile: TileDef, hex := RegionMap.NOWHERE) -> Dictionary[ResourceDef, float]:
	var gatherers := maxi(_land.get_gatherers_of(tile).size(), 1)
	# The first one was there from the start.
	var tiles_per_gatherer := maxf(_land.get_hexes(tile).size() - 1.0, 0.0) / gatherers
	return _discounted(Amounts.times(tile.cost, pow(tile.cost_growth, tiles_per_gatherer)
			* pow(tile.cost_growth_per_gatherer, gatherers - 1)), tile, hex)


func _discounted(cost: Dictionary[ResourceDef, float], definition: DataDef,
		hex: Vector2i) -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(Amounts.times(cost,
			_modifiers.get_factor(ModifierDef.Stat.BUILD_PRICE, definition, hex)))
