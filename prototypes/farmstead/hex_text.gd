class_name HexText extends RefCounted
## Says in words what is on a hex: the land, buildings, ruins and caves. Only reads
## the game.

const SOIL_NAMES: Dictionary[TerrainMap.Soil, String] = {
	TerrainMap.Soil.POOR: "poor soil",
	TerrainMap.Soil.NORMAL: "normal soil",
	TerrainMap.Soil.RICH: "rich soil",
	TerrainMap.Soil.FROZEN: "frozen soil",
}
const CLIMATE_NAMES: Dictionary[TerrainMap.Climate, String] = {
	TerrainMap.Climate.FREEZING: "Freezing",
	TerrainMap.Climate.COLD: "Cold",
	TerrainMap.Climate.TEMPERATE: "Temperate",
	TerrainMap.Climate.HOT: "Hot",
	TerrainMap.Climate.SCORCHING: "Scorching",
}

var _world: World
var _settlement: Settlement


func _init(world: World) -> void:
	_world = world
	_settlement = world.current


## [param placing] is what the player is about to put there, or null.
func describe(hex: Vector2i, placing: DataDef = null) -> String:
	var site := _world.projects.get_at(_settlement.region, hex)
	if site != null:
		return ProjectSection.describe(site) + "\nClick for details"
	if _settlement.buildings.get_at(hex) != null:
		return describe_building(hex) + "\nClick for details"
	if _settlement.map.ruins.has(hex):
		return "Ancient ruins\n%s" % ("Click to explore" if _settlement.workforce.count > 0
				else "You need a worker to explore them")
	if _settlement.map.landmarks.has(hex):
		return _describe_landmark(hex)
	if _settlement.map.is_ice(hex):
		return _with_wild("Ice: nothing can be built here, but carriers cross it as fast as on road",
				hex)
	if _settlement.map.is_open_water(hex):
		return _with_wild("Water: %s" % _describe_crossing(), hex)
	if _settlement.map.terrain.mountains.has(hex):
		return _describe_mountain(hex)
	return _describe_land(hex, placing)


func _describe_crossing() -> String:
	if _settlement.ways.has_boats():
		return "carriers go over it by boat, faster than on a road"
	return "carriers cross it on bridges, as fast as on road" if _settlement.ways.has_bridges() \
			else "carriers wade through slowly until there are bridges"


# --- Buildings ---

func describe_building(hex: Vector2i) -> String:
	var building := _settlement.buildings.get_at(hex)
	var definition := building.definition
	var lines := PackedStringArray([definition.display_name])
	if definition.grows_in_place:
		lines[0] += ", size %d" % (building.level + 1)
	if definition.housing != null:
		lines.append_array(_describe_home(building))
	elif definition.production != null:
		lines.append_array(_describe_production(building))
	elif definition.gathering != null:
		lines.append_array(_describe_gathering(building))
	elif not definition.description.is_empty():
		lines.append(definition.description)
	if definition.housing == null and definition.pop_capacity > 0:
		lines.append("Room for %d workers" % _settlement.workforce.get_room(definition, hex))
	if definition.warms_land > 0 or definition.carries_water:
		lines.append_array(_describe_land_works(building))
	if not definition.income.is_empty():
		lines.append("Brings %s" % CostText.per_minute(definition.income))
	if building.needs_carrier():
		lines.append(_describe_carrier(hex))
	return "\n".join(lines)


func describe_field(hex: Vector2i) -> String:
	var tile := _settlement.land.get_planted(hex)
	var seconds := _settlement.land.get_grow_seconds(tile, hex)
	return "%s on %s, %s land%s\n%s, %s" % [tile.display_name,
			SOIL_NAMES[_settlement.map.get_soil(hex)],
			CLIMATE_NAMES[_settlement.map.get_climate(hex)].to_lower(), _describe_water(hex),
			_describe_harvest(tile, hex),
			"only grows when clicked" if is_inf(seconds) else "ripens in %.1f s" % seconds]


func describe_next_tier(hex: Vector2i) -> String:
	var next := _settlement.construction.get_next_tier(hex)
	if next == null:
		return ""
	var lines := PackedStringArray([next.display_name])
	if next.housing != null:
		lines.append("Room for %d workers" % _settlement.workforce.get_room(next, hex))
		lines.append("Uses " + CostText.per_minute(_settlement.upkeep.get_needs(next, hex)))
	else:
		lines.append(next.description)
	lines.append(CostText.cost(_settlement.construction.prices.get_building_cost(next, hex)))
	var unseen := PackedStringArray()
	for resource in _settlement.construction.get_unseen_costs(next):
		unseen.append(CostText.resource_name(resource))
	if not unseen.is_empty():
		lines.append("Not made here yet: %s" % ", ".join(unseen))
	return "\n".join(lines)


func describe_upgrade(hex: Vector2i, amount: BuyAmount) -> String:
	var building := _settlement.buildings.get_at(hex)
	if building == null or not _settlement.upgrades.can_have_levels(building):
		return ""
	var plan := _settlement.upgrades.plan(building, amount)
	var cost := plan.cost if plan.levels > 0 \
			else _settlement.upgrades.get_cost(building.level, building)
	var levels := maxi(plan.levels, 1)
	if building.definition.grows_in_place:
		return "Enlarge to size %d: %s%% more room for everything (%s)" % [
				building.level + 1 + levels,
				CostText.percent(_settlement.storage.get_growth(building, levels)),
				CostText.cost(cost)]
	var rules := _world.catalog.rules.buildings
	return ("Upgrade to level %d: workers here +%s%% faster (%s)\n"
			+ "Now: +%s%% speed, +%s%% output\nLevel %d: +%s%% output") % [
			building.level + levels,
			CostText.percent(rules.speed_per_level * levels),
			CostText.cost(cost),
			CostText.percent(_settlement.work_speed.get_skill(building) - 1.0),
			CostText.percent(rules.get_output_factor(building.level) - 1.0),
			rules.get_next_milestone(building.level),
			CostText.percent(rules.output_per_milestone)]


func describe_demolition(hex: Vector2i) -> String:
	match _settlement.construction.get_problem(hex):
		Construction.Problem.LAST_FIELD:
			return "Your last field has to stay"
		Construction.Problem.CAMP:
			return "The camp has to stay"
		Construction.Problem.WORKERS_NEED_ROOM:
			return "Can't be taken down: its workers have nowhere else to live"
	var refund := _settlement.construction.spending.get_refund(hex)
	return "Take down, nothing comes back" if refund.is_empty() \
			else "Take down, returns " + CostText.cost(refund)


func _describe_home(building: BuildingInstance) -> PackedStringArray:
	var hex := building.position
	var lines := PackedStringArray([
		"Room for %d workers" % _settlement.workforce.get_room(building.definition, hex),
		"Uses " + CostText.per_minute(_settlement.upkeep.get_needs(building.definition, hex)),
		"%s, heating %d%%" % [CLIMATE_NAMES[_settlement.map.get_climate(hex)],
				roundi(_settlement.heating.get_factor(hex) * 100.0)],
	])
	if building.definition.housing.accept_travellers:
		lines.insert(0, building.definition.description)
	var share := _settlement.upkeep.get_share(building.definition)
	if share < 0.995:
		lines.append("Supplied: %d%%" % floori(share * 100.0))
	return lines


func _describe_land_works(building: BuildingInstance) -> PackedStringArray:
	var definition := building.definition
	if definition.carries_water:
		return ["Full of water" if _settlement.map.has_water(building.position)
				else "Dry: no other channel links it to a river or lake"]
	return ["Uses " + CostText.per_minute(definition.upkeep),
			"Out of fuel: the land around it is cold and rests"
			if _settlement.land_works.is_resting(definition)
			else "The land within %d hexes is thawed and mild" % definition.warms_land]


func _describe_production(building: BuildingInstance) -> PackedStringArray:
	var production := _settlement.production
	var recipe := production.get_recipe(building)
	var lines := PackedStringArray([
		"%s make %s" % [CostText.cost(production.get_input(building, recipe)),
				CostText.cost(production.get_batch(building))],
		"Workers: %d, up to %s" % [building.worker_count,
				CostText.per_minute(production.get_output_per_minute(building))],
	])
	var problem := WorkList.describe_problem(_settlement, building, recipe)
	if not problem.is_empty():
		lines.append("Stands still: " + problem)
	if not building.definition.upkeep.is_empty():
		lines.append("Burns %s while someone works" % CostText.per_minute(
				_settlement.upkeep.get_needs(building.definition, building.position)))
	if not building.is_in_town:
		lines.append("Out of town: its carrier brings what it lacks and takes back what it makes")
	var here := _settlement.stores.get_goods(building.position)
	if not here.is_empty():
		lines.append("Here: " + CostText.cost(here))
	return lines


func _describe_gathering(building: BuildingInstance) -> PackedStringArray:
	if building.definition.is_mine():
		return ["Workers: %d, %s" % [building.worker_count,
				CostText.per_minute(_settlement.mining.get_output_per_minute(building))]]
	return [_describe_reach(building.definition, building.position),
		"Workers: %d, %s" % [building.worker_count,
				CostText.per_minute(_settlement.gathering.get_output_per_minute(building))]]


func _describe_reach(definition: BuildingDef, hex: Vector2i) -> String:
	var counts: Dictionary[TileDef, int] = {}
	for spot in _settlement.land.get_spots(definition, hex):
		counts[spot.tile] = counts.get(spot.tile, 0) + 1
	var parts := PackedStringArray()
	for tile in counts:
		parts.append("%d x %s" % [counts[tile], tile.display_name.to_lower()])
	return "In reach: " + ("nothing" if parts.is_empty() else ", ".join(parts))


func _describe_carrier(hex: Vector2i) -> String:
	var way := _settlement.ways.get_way_to_camp(hex)
	if not way.exists():
		return "No way to the camp: goods pile up, then work stops"
	var carried := _settlement.carriers.get_carried_per_minute(hex)
	var text := "Carrier: %.1f s to the camp, up to %s per minute\nWaiting: %s of %s" % [
			way.seconds, CostText.amount(carried),
			CostText.amount(_settlement.stores.get_total(hex)),
			CostText.amount(_settlement.stores.get_capacity(hex))]
	var made := Amounts.total(
			_settlement.goods.get_output_per_minute(_settlement.buildings.get_at(hex)))
	if made > carried:
		text += "\nThe carrier can't keep up. Better roads, faster carriers or bigger " \
				+ "loads bring more"
	return text


# --- Land ---

func _describe_land(hex: Vector2i, placing: DataDef) -> String:
	var land := _settlement.land
	var lines := PackedStringArray()
	if placing is BuildingDef and _settlement.construction.sites.can_place(placing, hex):
		if placing.housing != null:
			lines.append("%s here uses %s" % [placing.display_name,
					CostText.per_minute(_settlement.upkeep.get_needs(placing, hex))])
		elif placing.gathering != null:
			lines.append(_describe_reach(placing, hex))
	if land.get_planted(hex) != null:
		lines.append(describe_field(hex))
		lines.append("Right-click for details")
		return "\n".join(lines)
	lines.append("%s, %s%s%s" % [CLIMATE_NAMES[_settlement.map.get_climate(hex)],
			SOIL_NAMES[_settlement.map.get_soil(hex)], _describe_ground(hex), _describe_water(hex)])
	for tile in land.tiles:
		if land.has(tile, hex):
			lines.append(_describe_wild(tile, hex))
		elif tile.can_be_planted(_settlement.map.is_fertile):
			lines.append("%s: %s" % [tile.display_name, _describe_prospect(tile, hex)])
	if _settlement.map.is_protected_forest(hex):
		lines.append("Kept by the ancient grove: can't be cleared")
	var discount := 1.0 - _settlement.modifiers.get_factor(ModifierDef.Stat.BUILD_PRICE, null, hex)
	if discount > 0.0:
		lines.append("Building here costs %s%% less" % CostText.percent(discount))
	return "\n".join(lines)


# [param text], and what lives there.
func _with_wild(text: String, hex: Vector2i) -> String:
	for tile in _settlement.land.tiles:
		if _settlement.land.has(tile, hex):
			text += "\n" + _describe_wild(tile, hex)
	return text


func _describe_wild(tile: TileDef, hex: Vector2i) -> String:
	if tile.capacity > 1:
		return "%s: %d of %d" % [tile.display_name,
				floori(_settlement.land.get_amount(tile, hex)), tile.capacity]
	return "%s: %s" % [tile.display_name, _describe_harvest(tile, hex)
			if not _settlement.land.get_gatherers(tile, hex).is_empty()
			else "needs a building nearby that gathers it"]


# What planting there would bring, or why it can't be done.
func _describe_prospect(tile: TileDef, hex: Vector2i) -> String:
	var climate := _settlement.map.get_climate(hex)
	match _settlement.map.get_obstacle(tile, hex):
		TileDef.Obstacle.CLIMATE:
			return "too %s to grow here" % ("cold" if TerrainMap.is_cold(climate) else "hot")
		TileDef.Obstacle.GROUND, TileDef.Obstacle.SOIL:
			return "nothing grows on this ground"
	return "%s, would ripen in %.1f s" % [_describe_harvest(tile, hex),
			_settlement.land.get_expected_grow_seconds(tile, hex)]


func _describe_harvest(tile: TileDef, hex: Vector2i) -> String:
	var parts := PackedStringArray()
	var harvest := _settlement.land.get_yield(tile, hex)
	for resource in harvest:
		parts.append("%s %s" % [snappedf(harvest[resource], 0.1), CostText.resource_name(resource)])
	return ", ".join(parts) + " per harvest"


func _describe_ground(hex: Vector2i) -> String:
	match _settlement.map.get_ground(hex):
		TerrainMap.Ground.ROCK:
			return ", rocky"
		TerrainMap.Ground.SAND:
			return ", sandy"
	return ""


func _describe_water(hex: Vector2i) -> String:
	return ", watered" if _settlement.map.is_watered(hex) else ""


func _describe_landmark(hex: Vector2i) -> String:
	var landmark := _settlement.map.landmarks[hex]
	var text := "%s\n%s" % [landmark.display_name, landmark.description]
	return text + "\n" + _describe_mountain(hex) if _settlement.map.terrain.mountains.has(hex) else text


func _describe_mountain(hex: Vector2i) -> String:
	if _settlement.map.is_unexplored_cave(hex) and not _settlement.exploration.knows_caves():
		return "Unknown cave\nNobody here knows how to explore it yet"
	if _settlement.map.is_unexplored_cave(hex):
		return "Unknown cave\nClick to explore: " + CostText.cost(
				_settlement.exploration.get_cave_cost())
	var deposit := _settlement.map.get_known_deposit(hex)
	if deposit == null:
		return "Mountain"
	var mine := _world.catalog.get_mine()
	if not _settlement.construction.is_known(mine):
		return "Cave with %s\nNobody here can build a mine yet" % CostText.resource_name(deposit)
	return "Cave with %s\nClick to build a mine: %s" % [CostText.resource_name(deposit),
			CostText.cost(_settlement.construction.prices.get_building_cost(mine, hex))]
