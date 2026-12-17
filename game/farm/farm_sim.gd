class_name FarmSim
extends RefCounted
## Rules and state of one settlement: its fields, farmsteads, lumber camps,
## mines, huts, craft buildings, upgrades, workers, and the forests, ruins and
## caves around them. Has no nodes, input or
## drawing, so it can run headless in tests and be displayed by any view.

## Resources, land, buildings, workers or unlocks changed.
signal changed
signal harvested(hex: Vector2i, by_worker: bool)
signal chopped(hex: Vector2i)
signal ruins_explored(hex: Vector2i)
signal cave_explored(hex: Vector2i)
## A craft building or mine made one of its product.
signal produced(hex: Vector2i)
## The player clicked land or a craft building and sped it up a little.
signal worked(hex: Vector2i)

## Adding up fractions can end just short of 1.0, which would cost an extra
## click, so anything this close counts as finished.
const DONE := 0.9999

var balance: FarmBalance

var food := 0
var wood := 0
var settlement_hex: Vector2i
## Growth of each farmland, from 0.0 (bare) to 1.0 (ripe).
var farmland: Dictionary[Vector2i, float] = {}
## Growth of each forest, from 0.0 (just chopped) to 1.0 (fully grown).
var forests: Dictionary[Vector2i, float] = {}
## Set of hexes with unexplored ruins.
var ruins: Dictionary[Vector2i, bool] = {}
var farmsteads: Dictionary[Vector2i, GatheringPlace] = {}
var lumber_camps: Dictionary[Vector2i, GatheringPlace] = {}
var mines: Dictionary[Vector2i, Mine] = {}
## What the player knows each explored cave holds.
var explored_caves: Dictionary[Vector2i, MineralDefinition] = {}
## Set of hexes with a hut.
var huts: Dictionary[Vector2i, bool] = {}
var craft_buildings: Dictionary[Vector2i, CraftBuilding] = {}
var are_lumber_camps_unlocked := false
## All workers, whether they are assigned somewhere or not.
var worker_count := 0

var idle_worker_count: int:
	get:
		var count := worker_count
		for workplaces: Dictionary in [farmsteads, lumber_camps, mines, craft_buildings]:
			for workplace: Workplace in workplaces.values():
				count -= workplace.worker_count
		return count

var _terrain: TerrainMap
var _caves: Dictionary[Vector2i, MineralDefinition] = {}
var _minerals: Dictionary[MineralDefinition, int] = {}
var _products: Dictionary[CraftBuildingDefinition, int] = {}
var _upgrade_levels: Dictionary[UpgradeDefinition, int] = {}


func _init(terrain: TerrainMap, layout: StartingLayout, farm_balance: FarmBalance) -> void:
	_terrain = terrain
	balance = farm_balance
	settlement_hex = layout.settlement_hex
	farmland[layout.field_hex] = 0.0
	ruins = layout.ruins.duplicate()
	_caves = layout.caves
	for hex in terrain.forests:
		forests[hex] = 1.0


## Advances growth and workers. Call with a fixed timestep.
func tick(delta: float) -> void:
	for hex in farmland:
		if has_farmstead_in_reach(hex):
			farmland[hex] = minf(farmland[hex] + delta / get_grow_seconds(), 1.0)
	for hex in forests:
		forests[hex] = minf(forests[hex] + delta / balance.forest_regrow_seconds, 1.0)
	for hex in farmsteads:
		_tick_workers(farmsteads[hex], delta, get_harvest_seconds(),
				get_fields_in_farmstead_reach.bind(hex), _harvest.bind(true))
	for hex in lumber_camps:
		_tick_workers(lumber_camps[hex], delta, get_chop_seconds(),
				get_forests_in_camp_reach.bind(hex), _chop)
	for hex in mines:
		_advance_mine(hex, delta)
	for hex in craft_buildings:
		var building := craft_buildings[hex]
		_advance_craft(hex, building.worker_count * delta / get_craft_seconds(building.definition))


# --- Gathering by hand ---

## One click on farmland or a reachable forest: it grows by a fixed share, and
## is harvested or chopped right away if that makes it fully grown.
## One click on a craft building does part of the work on its next product.
func work(hex: Vector2i) -> bool:
	if farmland.has(hex):
		farmland[hex] = _grow_by_click(farmland[hex], balance.farmland_clicks)
		worked.emit(hex)
		harvest(hex)
		return true
	if can_reach_forest(hex):
		forests[hex] = _grow_by_click(forests[hex], balance.forest_clicks)
		worked.emit(hex)
		chop(hex)
		return true
	if craft_buildings.has(hex) and can_craft(hex):
		var strength := 1.0 + _get_bonus(UpgradeDefinition.Effect.CRAFT_CLICKS)
		worked.emit(hex)
		_advance_craft(hex, strength / craft_buildings[hex].definition.clicks_per_product)
		return true
	return false


## Harvests by hand, after which the farmland has to grow again.
## Returns false if there is nothing ripe on [param hex].
func harvest(hex: Vector2i) -> bool:
	return _harvest(hex, false)


## Chops a fully grown forest by hand, after which it has to grow back.
func chop(hex: Vector2i) -> bool:
	return can_reach_forest(hex) and _chop(hex)


func is_ripe(hex: Vector2i) -> bool:
	return farmland.has(hex) and farmland[hex] >= 1.0


## Food one harvest gives, or would give if [param hex] were farmland.
func get_food_per_harvest(hex: Vector2i) -> int:
	var basic_food := balance.get_soil_food(_terrain.soil[hex])
	return roundi(basic_food * (1.0 + _get_bonus(UpgradeDefinition.Effect.SOIL_YIELD)))


## Forests can only be worked by hand within reach of a lumber camp.
func can_reach_forest(hex: Vector2i) -> bool:
	return forests.has(hex) and _is_in_reach_of(lumber_camps.keys(), hex, balance.camp_reach)


# --- Ruins ---

## Someone has to go and look, so exploring needs a first worker.
func can_explore_ruins() -> bool:
	return worker_count > 0


func explore_ruins(hex: Vector2i) -> bool:
	if not ruins.has(hex) or not can_explore_ruins():
		return false
	ruins.erase(hex)
	food += balance.ruins_food
	wood += balance.ruins_wood
	are_lumber_camps_unlocked = true
	ruins_explored.emit(hex)
	changed.emit()
	return true


# --- Caves and mines ---

## Caves nobody has explored yet.
func get_unexplored_caves() -> Array[Vector2i]:
	return _caves.keys().filter(
			func(hex: Vector2i) -> bool: return not explored_caves.has(hex))


func is_unexplored_cave(hex: Vector2i) -> bool:
	return _caves.has(hex) and not explored_caves.has(hex)


func get_cave_cost() -> int:
	return _scaled_cost(balance.cave_base_cost, balance.mining_cost_growth, explored_caves.size())


## How many of balance.mining_equipment's products exploring takes.
func get_cave_equipment_cost() -> int:
	return _scaled_cost(
			balance.cave_base_equipment, balance.mining_cost_growth, explored_caves.size())


func can_explore_cave(hex: Vector2i) -> bool:
	return is_unexplored_cave(hex) and food >= get_cave_cost() \
			and _has_equipment(get_cave_equipment_cost())


func explore_cave(hex: Vector2i) -> bool:
	if not can_explore_cave(hex):
		return false
	var equipment := get_cave_equipment_cost()
	food -= get_cave_cost()
	_spend_equipment(equipment)
	explored_caves[hex] = _caves[hex]
	cave_explored.emit(hex)
	changed.emit()
	return true


func is_mine_site(hex: Vector2i) -> bool:
	return explored_caves.has(hex) and not mines.has(hex)


func get_mine_cost() -> int:
	return _scaled_cost(balance.mine_base_cost, balance.mining_cost_growth, mines.size())


func get_mine_wood_cost() -> int:
	return _scaled_cost(balance.mine_base_wood_cost, balance.mining_cost_growth, mines.size())


func get_mine_equipment_cost() -> int:
	return _scaled_cost(balance.mine_base_equipment, balance.mining_cost_growth, mines.size())


func can_build_mine(hex: Vector2i) -> bool:
	return is_mine_site(hex) and food >= get_mine_cost() and wood >= get_mine_wood_cost() \
			and _has_equipment(get_mine_equipment_cost())


func build_mine(hex: Vector2i) -> bool:
	if not can_build_mine(hex):
		return false
	var equipment := get_mine_equipment_cost()
	food -= get_mine_cost()
	wood -= get_mine_wood_cost()
	_spend_equipment(equipment)
	mines[hex] = Mine.new(explored_caves[hex])
	changed.emit()
	return true


func is_mineral_discovered(mineral: MineralDefinition) -> bool:
	return explored_caves.values().has(mineral)


func get_mineral_count(mineral: MineralDefinition) -> int:
	return _minerals.get(mineral, 0)


# --- Farmsteads ---

## Farmland only grows on its own within reach of a farmstead.
func has_farmstead_in_reach(hex: Vector2i) -> bool:
	return _is_in_reach_of(farmsteads.keys(), hex, get_farmstead_reach())


func get_farmstead_cost() -> int:
	if farmsteads.is_empty():
		return balance.first_farmstead_cost
	return _scaled_cost(
			balance.farmstead_base_cost, balance.farmstead_cost_growth, farmsteads.size() - 1)


func get_farmstead_wood_cost() -> int:
	return _scaled_wood_cost(
			balance.farmstead_base_wood_cost, balance.farmstead_cost_growth, farmsteads.size())


func can_afford_farmstead() -> bool:
	return food >= get_farmstead_cost() and wood >= get_farmstead_wood_cost()


## Open ground anywhere, except that the first farmstead has to reach the
## starting field, or it would have nothing to do.
func can_place_farmstead(hex: Vector2i) -> bool:
	if not _is_free(hex) or forests.has(hex):
		return false
	return not farmsteads.is_empty() \
			or _is_in_reach_of(farmland.keys(), hex, get_farmstead_reach())


func get_farmstead_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_farmstead)


func buy_farmstead_at(hex: Vector2i) -> bool:
	if not can_afford_farmstead() or not can_place_farmstead(hex):
		return false
	food -= get_farmstead_cost()
	wood -= get_farmstead_wood_cost()
	farmsteads[hex] = GatheringPlace.new()
	changed.emit()
	return true


## Fields that workers at a farmstead on [param farmstead_hex] harvest.
func get_fields_in_farmstead_reach(farmstead_hex: Vector2i) -> Array[Vector2i]:
	return HexMath.hexes_in_range(farmstead_hex, get_farmstead_reach()).filter(
			func(hex: Vector2i) -> bool: return farmland.has(hex))


# --- Farmland ---

## Free hexes next to any farmstead or farmland.
func get_expansion_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if farmsteads.is_empty():
		return result
	var seen: Dictionary[Vector2i, bool] = {}
	var owned := farmsteads.keys()
	owned.append_array(farmland.keys())
	for hex in owned:
		for neighbor in HexMath.neighbors(hex):
			if seen.has(neighbor):
				continue
			seen[neighbor] = true
			if _is_free(neighbor):
				result.append(neighbor)
	return result


## The price follows the average number of fields per farmstead, so another
## farmstead makes every further field cheaper.
func get_farmland_cost() -> int:
	var fields_per_farmstead := (farmland.size() - 1.0) / maxi(farmsteads.size(), 1)
	return _scaled_cost(
			balance.farmland_base_cost, balance.farmland_cost_growth, fields_per_farmstead)


func can_buy_farmland() -> bool:
	return food >= get_farmland_cost() and not get_expansion_hexes().is_empty()


## Turns a free hex into farmland. A forest standing there is cleared for good
## and gives wood, less if it was still growing back.
func buy_farmland_at(hex: Vector2i) -> bool:
	if not can_buy_farmland() or not get_expansion_hexes().has(hex):
		return false
	food -= get_farmland_cost()
	farmland[hex] = 0.0
	_clear_forest(hex)
	changed.emit()
	return true


# --- Workers ---

func get_worker_cost() -> int:
	var full_price := _scaled_cost(
			balance.worker_base_cost, balance.worker_cost_growth, worker_count)
	return ceili(full_price / (1.0 + _get_bonus(UpgradeDefinition.Effect.WORKER_PRICE)))


## How many workers the camp and huts have room for.
func get_housing() -> int:
	return balance.settlement_housing + huts.size() * get_hut_housing()


func can_hire_worker() -> bool:
	return not farmsteads.is_empty() and worker_count < get_housing() \
			and food >= get_worker_cost()


## New workers are idle until they are assigned to a workplace.
func hire_worker() -> bool:
	if not can_hire_worker():
		return false
	food -= get_worker_cost()
	worker_count += 1
	changed.emit()
	return true


## The building on a hex that workers can be assigned to, or null.
func get_workplace(hex: Vector2i) -> Workplace:
	if farmsteads.has(hex):
		return farmsteads[hex]
	if craft_buildings.has(hex):
		return craft_buildings[hex]
	if mines.has(hex):
		return mines[hex]
	return lumber_camps.get(hex)


func assign_worker(hex: Vector2i) -> bool:
	var workplace := get_workplace(hex)
	if workplace == null or idle_worker_count == 0:
		return false
	workplace.worker_count += 1
	if workplace is GatheringPlace:
		# A full cooldown means moving workers around gains nothing.
		workplace.cooldowns.append(
				get_harvest_seconds() if farmsteads.has(hex) else get_chop_seconds())
	changed.emit()
	return true


func unassign_worker(hex: Vector2i) -> bool:
	var workplace := get_workplace(hex)
	if workplace == null or workplace.worker_count == 0:
		return false
	workplace.worker_count -= 1
	if workplace is GatheringPlace:
		workplace.cooldowns.pop_back()
	changed.emit()
	return true


## How many workers it takes to gather everything that grows around a farmstead
## or lumber camp. More than that would stand around waiting. Mines and craft
## buildings can use any number.
func get_useful_worker_count(hex: Vector2i) -> int:
	if farmsteads.has(hex):
		return ceili(get_fields_in_farmstead_reach(hex).size()
				* get_harvest_seconds() / get_grow_seconds())
	return ceili(get_forests_in_camp_reach(hex).size()
			* get_chop_seconds() / balance.forest_regrow_seconds)


# --- Huts ---

## Huts need wood, so they come after the first lumber camp.
func are_huts_unlocked() -> bool:
	return not lumber_camps.is_empty()


func get_hut_cost() -> int:
	return _scaled_cost(balance.hut_base_cost, balance.hut_cost_growth, huts.size())


func get_hut_wood_cost() -> int:
	return _scaled_cost(balance.hut_base_wood_cost, balance.hut_cost_growth, huts.size())


func can_afford_hut() -> bool:
	return are_huts_unlocked() and food >= get_hut_cost() and wood >= get_hut_wood_cost()


## The village grows outward: huts and craft buildings touch the camp or each
## other. Trees in the way are cleared, so a forest can't box the village in.
func can_place_in_village(hex: Vector2i) -> bool:
	if not _is_free(hex):
		return false
	for neighbor in HexMath.neighbors(hex):
		if neighbor == settlement_hex or huts.has(neighbor) or craft_buildings.has(neighbor):
			return true
	return false


func get_village_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_in_village)


func buy_hut_at(hex: Vector2i) -> bool:
	if not can_afford_hut() or not can_place_in_village(hex):
		return false
	food -= get_hut_cost()
	wood -= get_hut_wood_cost()
	huts[hex] = true
	_clear_forest(hex)
	changed.emit()
	return true


# --- Craft buildings ---

## The village needs its first hut before anyone specializes in a craft.
func are_craft_buildings_unlocked() -> bool:
	return not huts.is_empty()


## Nobody builds a smelter before finding ore.
func is_craft_known(definition: CraftBuildingDefinition) -> bool:
	return are_craft_buildings_unlocked() \
			and definition.minerals_per_product.keys().all(is_mineral_discovered)


func count_craft_buildings(definition: CraftBuildingDefinition) -> int:
	return craft_buildings.values().filter(func(building: CraftBuilding) -> bool:
		return building.definition == definition).size()


func get_craft_building_cost(definition: CraftBuildingDefinition) -> int:
	return _scaled_cost(definition.base_food_cost, definition.cost_growth,
			count_craft_buildings(definition))


func get_craft_building_wood_cost(definition: CraftBuildingDefinition) -> int:
	return _scaled_cost(definition.base_wood_cost, definition.cost_growth,
			count_craft_buildings(definition))


func can_afford_craft_building(definition: CraftBuildingDefinition) -> bool:
	return is_craft_known(definition) and food >= get_craft_building_cost(definition) \
			and wood >= get_craft_building_wood_cost(definition)


func buy_craft_building_at(hex: Vector2i, definition: CraftBuildingDefinition) -> bool:
	if not can_afford_craft_building(definition) or not can_place_in_village(hex):
		return false
	food -= get_craft_building_cost(definition)
	wood -= get_craft_building_wood_cost(definition)
	craft_buildings[hex] = CraftBuilding.new(definition)
	_clear_forest(hex)
	changed.emit()
	return true


## How many of a building's products are in stock.
func get_product_count(definition: CraftBuildingDefinition) -> int:
	return _products.get(definition, 0)


func count_craft_workers(definition: CraftBuildingDefinition) -> int:
	var count := 0
	for building: CraftBuilding in craft_buildings.values():
		if building.definition == definition:
			count += building.worker_count
	return count


## Sends an idle worker to the building of this kind that has the fewest.
func assign_craft_worker(definition: CraftBuildingDefinition) -> bool:
	var hexes := _get_craft_hexes_by_workers(definition)
	return not hexes.is_empty() and assign_worker(hexes.front())


func unassign_craft_worker(definition: CraftBuildingDefinition) -> bool:
	var hexes := _get_craft_hexes_by_workers(definition)
	return not hexes.is_empty() and unassign_worker(hexes.back())


## Whether a craft building has everything its next product needs.
func can_craft(hex: Vector2i) -> bool:
	var definition := craft_buildings[hex].definition
	if food < definition.food_per_product or wood < definition.wood_per_product:
		return false
	for mineral in definition.minerals_per_product:
		if get_mineral_count(mineral) < definition.minerals_per_product[mineral]:
			return false
	return true


# --- Upgrades ---

func get_upgrade_level(upgrade: UpgradeDefinition) -> int:
	return _upgrade_levels.get(upgrade, 0)


func get_upgrade_cost(upgrade: UpgradeDefinition) -> int:
	return _scaled_cost(upgrade.base_cost, upgrade.cost_growth, get_upgrade_level(upgrade))


func can_buy_upgrade(definition: CraftBuildingDefinition, upgrade: UpgradeDefinition) -> bool:
	return definition.upgrades.has(upgrade) and count_craft_buildings(definition) > 0 \
			and get_upgrade_level(upgrade) < upgrade.max_level \
			and get_product_count(definition) >= get_upgrade_cost(upgrade)


func buy_upgrade(definition: CraftBuildingDefinition, upgrade: UpgradeDefinition) -> bool:
	if not can_buy_upgrade(definition, upgrade):
		return false
	_products[definition] -= get_upgrade_cost(upgrade)
	_upgrade_levels[upgrade] = get_upgrade_level(upgrade) + 1
	changed.emit()
	return true


## Seconds for farmland to ripen on its own. Upgrades never touch clicks, so
## production slowly outgrows clicking.
func get_grow_seconds() -> float:
	return balance.grow_seconds / (1.0 + _get_bonus(UpgradeDefinition.Effect.GROWTH_SPEED))


func get_harvest_seconds() -> float:
	return balance.worker_harvest_seconds \
			/ (1.0 + _get_bonus(UpgradeDefinition.Effect.HARVEST_SPEED))


func get_chop_seconds() -> float:
	return balance.worker_chop_seconds \
			/ (1.0 + _get_bonus(UpgradeDefinition.Effect.CHOP_SPEED))


func get_mining_seconds(mineral: MineralDefinition) -> float:
	return mineral.seconds_per_piece \
			/ (1.0 + _get_bonus(UpgradeDefinition.Effect.MINING_SPEED))


## Time one worker needs for one product.
func get_craft_seconds(definition: CraftBuildingDefinition) -> float:
	return definition.seconds_per_product \
			/ (1.0 + _get_bonus(UpgradeDefinition.Effect.CRAFT_SPEED))


func get_farmstead_reach() -> int:
	return balance.farmstead_reach \
			+ roundi(_get_bonus(UpgradeDefinition.Effect.FARMSTEAD_REACH))


func get_wood_per_chop() -> int:
	return balance.wood_per_chop + roundi(_get_bonus(UpgradeDefinition.Effect.WOOD_PER_CHOP))


func get_hut_housing() -> int:
	return balance.hut_housing + roundi(_get_bonus(UpgradeDefinition.Effect.HUT_HOUSING))


# --- Lumber camps ---

func get_lumber_camp_cost() -> int:
	return _scaled_cost(balance.camp_base_cost, balance.camp_cost_growth, lumber_camps.size())


func get_lumber_camp_wood_cost() -> int:
	return _scaled_wood_cost(
			balance.camp_base_wood_cost, balance.camp_cost_growth, lumber_camps.size())


func can_afford_lumber_camp() -> bool:
	return are_lumber_camps_unlocked and food >= get_lumber_camp_cost() \
			and wood >= get_lumber_camp_wood_cost()


## Camps stand on open ground anywhere on the map, near at least one forest.
func can_place_lumber_camp(hex: Vector2i) -> bool:
	return _is_free(hex) and not forests.has(hex) and not get_forests_in_camp_reach(hex).is_empty()


func get_lumber_camp_sites() -> Array[Vector2i]:
	return _terrain.soil.keys().filter(can_place_lumber_camp)


## Forests a camp on [param camp_hex] works, or would work if built there.
func get_forests_in_camp_reach(camp_hex: Vector2i) -> Array[Vector2i]:
	return HexMath.hexes_in_range(camp_hex, balance.camp_reach).filter(
			func(hex: Vector2i) -> bool: return forests.has(hex))


func buy_lumber_camp_at(hex: Vector2i) -> bool:
	if not can_afford_lumber_camp() or not can_place_lumber_camp(hex):
		return false
	food -= get_lumber_camp_cost()
	wood -= get_lumber_camp_wood_cost()
	lumber_camps[hex] = GatheringPlace.new()
	changed.emit()
	return true


# --- Shared rules ---

func _grow_by_click(growth: float, clicks_to_grow: int) -> float:
	var result := growth + 1.0 / clicks_to_grow
	return 1.0 if result >= DONE else result


func _harvest(hex: Vector2i, by_worker: bool) -> bool:
	if not is_ripe(hex):
		return false
	farmland[hex] = 0.0
	food += get_food_per_harvest(hex)
	harvested.emit(hex, by_worker)
	changed.emit()
	return true


func _chop(hex: Vector2i) -> bool:
	if forests[hex] < 1.0:
		return false
	forests[hex] = 0.0
	wood += get_wood_per_chop()
	chopped.emit(hex)
	changed.emit()
	return true


func _advance_mine(hex: Vector2i, delta: float) -> void:
	var mine := mines[hex]
	mine.progress += mine.worker_count * delta / get_mining_seconds(mine.mineral)
	while mine.progress >= DONE:
		mine.progress = maxf(mine.progress - 1.0, 0.0)
		_minerals[mine.mineral] = get_mineral_count(mine.mineral) + 1
		produced.emit(hex)
		changed.emit()


# Work only moves forward while the ingredients for the next product are there.
func _advance_craft(hex: Vector2i, amount: float) -> void:
	if amount <= 0.0 or not can_craft(hex):
		return
	var building := craft_buildings[hex]
	building.progress += amount
	while building.progress >= DONE and can_craft(hex):
		building.progress = maxf(building.progress - 1.0, 0.0)
		_craft(hex, building.definition)


func _craft(hex: Vector2i, definition: CraftBuildingDefinition) -> void:
	food -= definition.food_per_product
	wood -= definition.wood_per_product
	for mineral in definition.minerals_per_product:
		_minerals[mineral] -= definition.minerals_per_product[mineral]
	_products[definition] = get_product_count(definition) + 1
	produced.emit(hex)
	changed.emit()


func _get_craft_hexes_by_workers(definition: CraftBuildingDefinition) -> Array[Vector2i]:
	var hexes: Array[Vector2i] = craft_buildings.keys().filter(
			func(hex: Vector2i) -> bool: return craft_buildings[hex].definition == definition)
	hexes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return craft_buildings[a].worker_count < craft_buildings[b].worker_count)
	return hexes


func _has_equipment(amount: int) -> bool:
	return balance.mining_equipment == null or get_product_count(balance.mining_equipment) >= amount


func _spend_equipment(amount: int) -> void:
	if balance.mining_equipment != null:
		_products[balance.mining_equipment] = get_product_count(balance.mining_equipment) - amount


func _get_bonus(effect: UpgradeDefinition.Effect) -> float:
	var bonus := 0.0
	for upgrade in _upgrade_levels:
		if upgrade.effect == effect:
			bonus += upgrade.amount_per_level * _upgrade_levels[upgrade]
	return bonus


func _clear_forest(hex: Vector2i) -> void:
	if forests.has(hex):
		wood += floori(balance.wood_from_clearing * forests[hex])
		forests.erase(hex)


# get_targets returns the hexes in reach, and gather collects one of them if it
# is ready. Workers with nothing to gather stay ready instead of skipping turns.
func _tick_workers(workplace: GatheringPlace, delta: float, seconds_per_job: float,
		get_targets: Callable, gather: Callable) -> void:
	for i in workplace.cooldowns.size():
		workplace.cooldowns[i] -= delta
		if workplace.cooldowns[i] > 0.0:
			continue
		if _gather_next(workplace, get_targets.call(), gather):
			workplace.cooldowns[i] += seconds_per_job
		else:
			workplace.cooldowns[i] = 0.0


func _gather_next(workplace: GatheringPlace, hexes: Array[Vector2i], gather: Callable) -> bool:
	for step in hexes.size():
		var index := (workplace.next_target + step) % hexes.size()
		if gather.call(hexes[index]):
			workplace.next_target = (index + 1) % hexes.size()
			return true
	return false


func _is_free(hex: Vector2i) -> bool:
	return _terrain.soil.has(hex) and hex != settlement_hex and not farmland.has(hex) \
			and not farmsteads.has(hex) and not lumber_camps.has(hex) and not huts.has(hex) \
			and not craft_buildings.has(hex) and not ruins.has(hex)


func _is_in_reach_of(sources: Array[Vector2i], hex: Vector2i, reach: int) -> bool:
	for source in sources:
		if HexMath.distance(source, hex) <= reach:
			return true
	return false


func _scaled_cost(base: int, growth: float, owned: float) -> int:
	return ceili(base * pow(growth, owned))


## The first farmstead and lumber camp cost no wood. Nothing produces wood until the first
## lumber camp stands, so charging for it could leave the player stuck.
func _scaled_wood_cost(base: int, growth: float, owned: int) -> int:
	return 0 if owned == 0 else _scaled_cost(base, growth, owned - 1)


## A building that workers can be assigned to.
class Workplace:
	var worker_count := 0


## Its workers each walk to something in reach, gather it and come back.
class GatheringPlace extends Workplace:
	## Seconds until each worker can gather again.
	var cooldowns: Array[float] = []
	## Where workers resume looking, so everything in reach gets a turn.
	var next_target := 0


class Mine extends Workplace:
	var mineral: MineralDefinition
	## How much of the next piece is dug up, from 0.0 to 1.0.
	var progress := 0.0

	func _init(mined_mineral: MineralDefinition) -> void:
		mineral = mined_mineral


class CraftBuilding extends Workplace:
	var definition: CraftBuildingDefinition
	## How much of the next product is done, from 0.0 to 1.0.
	var progress := 0.0

	func _init(building_definition: CraftBuildingDefinition) -> void:
		definition = building_definition
