extends TestCase
## The real data files. Only checks that things fit together, never what a number
## is, so balancing can't break these.

var catalog := Catalog.load_all()


func test_every_discovery_can_be_reached() -> void:
	var made: Array = catalog.discoveries.values().filter(
			func(discovery: DiscoveryDef) -> bool: return discovery.is_given)
	check(not made.is_empty(), "something is known from the start")
	var count := 0
	while made.size() != count:
		count = made.size()
		for discovery: DiscoveryDef in catalog.discoveries.values():
			var is_next := made.any(func(other: DiscoveryDef) -> bool:
				return HexMath.distance(other.hex, discovery.hex) == 1)
			if not made.has(discovery) and is_next and discovery.discovery_req.all(made.has):
				made.append(discovery)
	check_equal(made.size(), catalog.discoveries.size(), "discoveries that can be made")


## Needs neither a building nor a resource that can only come later.
func test_everything_can_be_built_in_some_order() -> void:
	var have: Dictionary[ResourceDef, bool] = {}
	for resource in catalog.rules.exploration.ruins_reward:
		have[resource] = true
	for resource in catalog.get_deposits():
		have[resource] = true
	for outpost: OutpostDef in catalog.outposts.values():
		have[outpost.gathers] = true
	var built: Dictionary[BuildingDef, bool] = {}
	var count := -1
	while built.size() != count:
		count = built.size()
		for building: BuildingDef in catalog.buildings.values():
			var is_known := building.built_after == null or built.has(building.built_after)
			if is_known and _has_all(have, building.cost):
				built[building] = true
				for resource in _get_products(building, have):
					have[resource] = true
	var missing := catalog.buildings.values().filter(
			func(building: BuildingDef) -> bool: return not built.has(building))
	check_equal(missing.map(func(building: BuildingDef) -> StringName: return building.id),
			[], "buildings nobody can ever build")


func test_every_project_changes_something_everywhere() -> void:
	for project: ProjectDef in catalog.projects.values():
		var opens_something := catalog.buildings.values().any(
				func(building: BuildingDef) -> bool: return building.needs_project == project)
		check(opens_something or not project.modifiers.is_empty()
				or project == catalog.rules.world.gate, "%s" % project.id)


func test_discoveries_wait_for_stages_that_exist() -> void:
	for discovery: DiscoveryDef in catalog.discoveries.values():
		if discovery.needs_project != null:
			check(discovery.needs_stages <= discovery.needs_project.stages.size(),
					"%s" % discovery.id)


## Otherwise neither of them could ever be had.
func test_no_project_waits_for_a_discovery_that_waits_for_it() -> void:
	for discovery: DiscoveryDef in catalog.discoveries.values():
		var open: Array[DiscoveryDef] = [discovery]
		var needed: Array[DiscoveryDef] = []
		while not open.is_empty():
			var next: DiscoveryDef = open.pop_back()
			var before := next.discovery_req.duplicate()
			if next.needs_project != null:
				before.append_array(next.needs_project.discovery_req)
			for other in before:
				if not needed.has(other):
					needed.append(other)
					open.append(other)
		check(not needed.has(discovery), "%s" % discovery.id)


## A wrong number in a data file would go unnoticed otherwise.
func test_vents_warm_cold_land_and_channels_lead_from_water() -> void:
	var world := _start_game(3)
	world.current.map.reveal_around(world.current.buildings.center, 40)
	var sites := world.current.construction.sites
	for building: BuildingDef in catalog.buildings.values():
		check(building.placement_rules.all(BuildingDef.Placement.values().has),
				"%s has rules that exist" % building.id)
		if building.warms_land > 0:
			check(not sites.get_sites(building).is_empty() and sites.get_sites(building).all(
					func(hex: Vector2i) -> bool:
						return TerrainMap.is_cold(world.current.map.terrain.get_climate(hex))),
					"%s goes on cold land" % building.id)
		if building.carries_water:
			check(not sites.get_sites(building).is_empty() and sites.get_sites(building).all(
					world.current.map.is_waterside), "%s goes next to water" % building.id)


## Anything in a project that nobody can make would leave it a ruin forever.
func test_great_projects_can_be_finished() -> void:
	var makes: Array = catalog.get_deposits()
	for building: BuildingDef in catalog.buildings.values():
		makes.append_array(building.income.keys())
		if building.gathering != null:
			for tile in building.gathering.resource_tiles:
				makes.append_array(tile.yields.keys())
		if building.production != null:
			for recipe in building.production.recipes:
				makes.append_array(recipe.output.keys())
	for outpost: OutpostDef in catalog.outposts.values():
		makes.append(outpost.gathers)
	for project: ProjectDef in catalog.projects.values() + catalog.wonders.values():
		check(project.shape.has(Vector2i.ZERO), "%s covers the hex picked for it" % project.id)
		check(not project.stages.is_empty(), "%s has stages" % project.id)
		for stage in project.stages:
			check(not stage.cost.is_empty() and stage.cost.keys().all(makes.has),
					"%s of %s" % [stage.display_name, project.id])


func test_every_wonder_lies_somewhere_in_every_world() -> void:
	for world_seed in 20:
		var map := WorldMap.generate(world_seed, catalog)
		var found: Dictionary[WonderDef, WorldRegion] = {}
		for region: WorldRegion in map.regions.values():
			if region.wonder != null:
				check(not found.has(region.wonder), "%s only once" % region.wonder.id)
				found[region.wonder] = region
		check_equal(found.size(), catalog.wonders.size(), "all of them, seed %d" % world_seed)
		var nearest := 1000
		for wonder in found:
			var region := found[wonder]
			nearest = mini(nearest, HexMath.distance(region.hex, World.HOME))
			check(wonder.regions.is_empty() or wonder.regions.has(region.kind),
					"%s in the right land" % wonder.id)
			check(not wonder.only_by_sea or map.is_by_sea(region.hex), "%s by sea" % wonder.id)
		check(nearest <= WorldWonders.NEAR, "one is close to home")


func test_every_world_has_delves_and_one_is_near() -> void:
	for world_seed in 10:
		var map := WorldMap.generate(world_seed, catalog)
		var way_home := map.get_land_distances(World.HOME)
		var nearest := 1000
		for region: WorldRegion in map.regions.values():
			if region.get_delve() != null:
				nearest = mini(nearest, way_home.get(region.hex, 1000))
				check(region.wonder == null and not region.has_finds(), "nothing else there")
		check(nearest <= 8, "one is %d steps away, seed %d" % [nearest, world_seed])


func test_every_world_has_all_kinds_of_delves() -> void:
	for world_seed in 10:
		var kinds := {}
		for region: WorldRegion in WorldMap.generate(world_seed, catalog).regions.values():
			if region.get_delve() != null:
				kinds[region.get_delve()] = kinds.get(region.get_delve(), 0) + 1
		for place: PlaceDef in catalog.places.values():
			if place is DelveDef:
				check_equal(kinds.get(place, 0), place.count, "%s, seed %d" % [place.id, world_seed])


func test_older_worlds_get_new_kinds_of_delves() -> void:
	var map := WorldMap.generate(3, catalog)
	var mines: Array[Vector2i] = []
	for region: WorldRegion in map.regions.values():
		if region.get_delve() == null:
			continue
		if region.place.id == &"old_mines":
			mines.append(region.hex)
		else:
			region.place = null
	var loaded := WorldMap.from_save_data(map.to_save_data(), catalog)
	var delves := loaded.regions.values().filter(
			func(region: WorldRegion) -> bool: return region.get_delve() != null)
	check_equal(delves.size(), 13, "four mines and three of each other kind")
	check(mines.all(func(hex: Vector2i) -> bool:
		return loaded.regions[hex].place.id == &"old_mines"), "the mines are where they were")


## Nobody should find the same thing in two kinds of places.
func test_every_treasure_is_in_one_kind_of_delve() -> void:
	var found: Array[TreasureDef] = []
	for place: PlaceDef in catalog.places.values():
		if place is DelveDef:
			for treasure: TreasureDef in place.treasures:
				check(not found.has(treasure), "%s is only in one" % treasure.id)
				found.append(treasure)
	check_equal(found.size(), catalog.treasures.size(), "all of them")


func test_every_treasure_says_what_it_does() -> void:
	for treasure: TreasureDef in catalog.treasures.values():
		check(not treasure.describe(1).contains("{"), "%s has a number" % treasure.id)
		check(treasure.describe(6) != treasure.describe(1), "%s grows" % treasure.id)
		check(catalog.buildings.values().any(treasure.fits), "%s fits somewhere" % treasure.id)


## Otherwise a carrier that is busy already would leave all of it lying there.
func test_treasures_that_make_more_also_carry_more() -> void:
	for treasure: TreasureDef in catalog.treasures.values():
		var stats := treasure.modifiers.map(
				func(modifier: ModifierDef) -> ModifierDef.Stat: return modifier.stat)
		var makes_more := stats.has(ModifierDef.Stat.OUTPUT) \
				or stats.has(ModifierDef.Stat.WORK_SPEED)
		if makes_more and not treasure.fits_into.has(&"learning"):
			check(stats.has(ModifierDef.Stat.CARRIER_LOAD), String(treasure.id))


## Two kinds in one region would hide one of them. What home can make needs no outpost.
func test_every_region_has_at_most_one_kind_of_outpost() -> void:
	var taken: Array[RegionDef] = []
	for outpost: OutpostDef in catalog.outposts.values():
		check(not catalog.recipes.values().any(func(recipe: RecipeDef) -> bool:
			return recipe.output.has(outpost.gathers)) and not outpost.gathers.is_deposit(),
				"%s is only found there" % outpost.gathers.id)
		for region in outpost.regions:
			check(not taken.has(region), "%s in %s" % [outpost.id, region.id])
			taken.append(region)


## Every discovery has to fit into the stores in the end. Storehouses grow dearer faster
## than they add room, so at some point the next one would cost more than fits.
func test_enough_storehouses_can_be_built_for_every_discovery() -> void:
	var game := _start_game(3)
	var storage := game.current.storage
	var discoveries: Array = catalog.discoveries.values().filter(
			func(discovery: DiscoveryDef) -> bool: return not discovery.cost.is_empty())
	discoveries.sort_custom(func(a: DiscoveryDef, b: DiscoveryDef) -> bool:
		return _get_knowledge_cost(a) < _get_knowledge_cost(b))
	var known: Array[StringName] = []
	for discovery: DiscoveryDef in discoveries:
		while not _fits(discovery.cost, storage):
			var is_built := _build_storehouse(game.current)
			check(is_built, "one more storehouse for %s" % discovery.id)
			if not is_built:
				return
		known.append(discovery.id)
		game.discoveries.load_save_data({"made": known}, catalog)
	for building: BuildingDef in catalog.buildings.values():
		check(_fits(building.cost, storage), "the first %s" % building.id)
	# Whichever kind of outpost comes last is the dearest.
	var growth := pow(catalog.rules.outposts.cost_growth, catalog.outposts.size() - 1)
	for outpost: OutpostDef in catalog.outposts.values():
		check(_fits(Amounts.times(outpost.cost, growth), storage), "%s as the last" % outpost.id)


## A player who happens to find an ore last has to get there without its metal. Full
## storage always pays for more of the rest, so the amounts don't matter.
func test_the_way_to_a_metal_never_needs_that_metal() -> void:
	var bronze := catalog.resources[&"bronze_bar"]
	var iron := catalog.resources[&"iron_bar"]
	var on_the_way: Array[StringName] = [&"mines", &"watchtower", &"storehouse", &"quarry",
			&"brickworks", &"forge"]
	for id in on_the_way:
		var building := catalog.buildings[id]
		check(not building.cost.has(bronze) and not building.cost.has(iron), "price of %s" % id)
		# One of these is enough; of the others it may take many.
		if id not in [&"brickworks", &"forge"]:
			check(building.later_costs.all(func(later: LaterCost) -> bool:
				return later.resource != bronze and later.resource != iron), "later %s" % id)
	for id: StringName in [&"prospecting", &"masonry", &"metalworking"]:
		check(not catalog.discoveries[id].cost.has(bronze), "%s takes no bronze" % id)
	for id: StringName in [&"bronze_smithing", &"iron_smithing"]:
		check(not catalog.discoveries[id].cost.has(iron), "%s takes no iron" % id)


func test_new_maps_are_playable() -> void:
	for map_seed in 12:
		var world := _start_game(map_seed)
		var settlement := world.current
		var farmstead := catalog.buildings[&"farmstead"]
		check(settlement.land.count_planted() == 1, "map %d has a field" % map_seed)
		check(not settlement.construction.sites.get_sites(farmstead).is_empty(),
				"map %d has room for a farmstead" % map_seed)
		check(not _get_visible_ruins(world).is_empty(),
				"map %d shows ruins" % map_seed)
		for id: StringName in [&"rocks", &"sands"]:
			check(settlement.land.get_hexes(catalog.tiles[id]).any(
					func(hex: Vector2i) -> bool:
						return HexMath.distance(hex, settlement.buildings.center) <= 12),
					"map %d has %s near the camp" % [map_seed, id])
		var held := world.current.map.deposits.values()
		for resource in catalog.get_deposits():
			check(not resource.is_mandatory or held.has(resource),
					"map %d has %s" % [map_seed, resource.id])


func test_the_same_seed_gives_the_same_map() -> void:
	var data := [_start_game(5).current.to_save_data(),
			_start_game(5).current.to_save_data(), _start_game(6).current.to_save_data()]
	for part: String in ["terrain", "layout"]:
		check(data[0][part] == data[1][part], "same %s" % part)
		check(data[0][part] != data[2][part], "different %s" % part)


func test_the_camp_can_be_improved_step_by_step() -> void:
	var settlement := _start_game(3).current
	var steps := 0
	for resource: ResourceDef in [catalog.resources[&"grain"], catalog.resources[&"wood"]]:
		settlement.storage.add(resource.id, 1000.0)
	while settlement.construction.rebuild(settlement.buildings.center):
		steps += 1
	check_equal(steps, 3, "stone tools, fire and shelters")
	check(not settlement.steady_income.get_per_minute().is_empty(), "teaches something")


## Click, farmstead, worker, ruins, logging, lumber yard, hut: the way every game
## starts, with nothing given.
func test_the_opening_works() -> void:
	var world := _start_game(3)
	var settlement := world.current
	var field: Vector2i = settlement.land.get_hexes(catalog.tiles[&"grain_field"])[0]
	_click_for(settlement, field, &"farmstead")
	check(_build(settlement, &"farmstead"), "a farmstead")
	while not settlement.workforce.can_hire():
		settlement.click(field)
	settlement.workforce.hire()
	check(world.current.exploration.explore_ruins(_get_visible_ruins(world)[0], settlement.workforce,
			settlement.storage), "ruins")
	check(world.discoveries.make(catalog.discoveries[&"logging"], settlement.storage),
			"ruins teach enough for logging")
	_click_for(settlement, field, &"lumber_yard")
	check(_build(settlement, &"lumber_yard"), "a lumber yard")
	check(settlement.construction.is_known(catalog.buildings[&"hut"]), "huts are next")


func _get_products(building: BuildingDef,
		have: Dictionary[ResourceDef, bool]) -> Array:
	var products: Array = []
	if building.gathering != null:
		for tile in building.gathering.resource_tiles:
			products.append_array(tile.yields.keys())
	if building.production != null:
		for recipe in building.production.recipes:
			if _has_all(have, recipe.input):
				products.append_array(recipe.output.keys())
	return products


func _has_all(have: Dictionary[ResourceDef, bool], cost: Dictionary[ResourceDef, float]) -> bool:
	return cost.keys().all(func(resource: ResourceDef) -> bool: return have.has(resource))


func _get_visible_ruins(world: World) -> Array[Vector2i]:
	return world.current.map.ruins.keys().filter(
			func(hex: Vector2i) -> bool: return world.current.map.revealed.has(hex))


func _start_game(map_seed: int) -> World:
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, 1000), map_seed)
	return World.start_new(terrain, StartingLayout.generate(terrain, map_seed, catalog), catalog,
			map_seed)


func _click_for(settlement: Settlement, field: Vector2i, id: StringName) -> void:
	for i in 20000:
		if settlement.construction.can_afford(catalog.buildings[id]):
			return
		settlement.click(field)


func _build(settlement: Settlement, id: StringName) -> bool:
	var definition := catalog.buildings[id]
	var sites := settlement.construction.sites.get_sites(definition)
	return not sites.is_empty() and settlement.construction.build(definition, sites[0])


func test_every_region_has_something_to_offer() -> void:
	for kind: RegionDef in catalog.regions.values():
		if kind.is_sea():
			continue
		check(not kind.soil_weights.is_empty(), "%s has soil" % kind.id)
		check(not kind.climates.is_empty(), "%s has a climate" % kind.id)
		check(kind.ores.size() >= kind.most_ores, "%s has enough ores" % kind.id)
		check(catalog.specialities.values().any(func(speciality: SpecialityDef) -> bool:
			return speciality.regions.has(kind) and not speciality.needs_river),
				"%s is always best at something" % kind.id)


func test_worlds_are_open_and_offer_a_choice() -> void:
	var first_step := catalog.rules.world.settlement_distance + WorldMap.NEAR
	for world_seed in 30:
		var map := WorldMap.generate(world_seed, catalog)
		var near: Dictionary[RegionDef, bool] = {}
		for hex in HexMath.hexes_in_range(World.HOME, first_step):
			if not map.get_region(hex).kind.is_sea():
				near[map.get_region(hex).kind] = true
		check(near.size() >= WorldMap.KINDS_NEAR_HOME, "a choice in world %d" % world_seed)
		check(map.get_distances(World.HOME, false, true).size() > 20,
				"room to look around in world %d" % world_seed)


func test_every_world_has_something_to_find() -> void:
	for world_seed in 12:
		var map := WorldMap.generate(world_seed, catalog)
		var counts: Dictionary[PlaceDef, int] = {}
		var nearest := 1 << 30
		var way_home := map.get_land_distances(World.HOME)
		for region: WorldRegion in map.regions.values():
			if region.place == null:
				continue
			counts[region.place] = counts.get(region.place, 0) + 1
			check(region.place.regions.is_empty() or region.place.regions.has(region.kind),
					"%s lies where it belongs" % region.place.id)
			nearest = mini(nearest, way_home.get(region.hex, nearest))
		for place: PlaceDef in catalog.places.values():
			check(counts.has(place), "%s in world %d" % [place.id, world_seed])
		check(nearest <= 6, "something close to home in world %d, not %d" % [world_seed, nearest])


## They open one after another, so a world without one of them would stop there.
func test_every_kind_of_outpost_has_a_place_near_home() -> void:
	for world_seed in 30:
		var map := WorldMap.generate(world_seed, catalog)
		map.see_around(World.HOME, catalog.rules.world.radius)
		var ways := map.get_distances(World.HOME, true, true)
		for outpost: OutpostDef in catalog.outposts.values():
			check(map.regions.values().any(func(region: WorldRegion) -> bool:
				return outpost.regions.has(region.kind) and region.guard == null \
						and (not outpost.only_by_sea or map.is_by_sea(region.hex)) \
						and ways.get(region.hex, 1 << 30) <= 8),
					"%s in world %d" % [outpost.id, world_seed])


func test_every_place_gives_something() -> void:
	for place: PlaceDef in catalog.places.values():
		check(not place.goods.is_empty() or place.is_relic() or place.uncovers > 0,
				"%s gives something" % place.id)
		check(not place.is_relic() or place.count == 1, "%s is one of a kind" % place.id)


func test_relics_are_guarded_and_the_first_place_is_not() -> void:
	for world_seed in 8:
		var map := WorldMap.generate(world_seed, catalog)
		var way_home := map.get_land_distances(World.HOME)
		var nearest: WorldRegion
		for region: WorldRegion in map.regions.values():
			if region.place == null:
				continue
			if region.place.is_relic():
				check(region.guard != null and region.guard.guards_relics
						and region.guard_strength > 10.0, "%s is guarded" % region.place.id)
			if region.place.is_one_near and way_home.has(region.hex) and (nearest == null
					or way_home[region.hex] < way_home[nearest.hex]):
				nearest = region
		check(nearest.guard == null, "the first one is free in world %d" % world_seed)


func _build_storehouse(settlement: Settlement) -> bool:
	var storehouse := catalog.buildings[&"storehouse"]
	var prices := settlement.construction.prices
	var built := settlement.buildings.get_of_kind(storehouse)
	var cost := prices.get_building_cost(storehouse) if built.is_empty() \
			else prices.get_growth_cost(built[0], built[0].level)
	if not _fits(cost, settlement.storage):
		return false
	if built.is_empty():
		settlement.buildings.build(storehouse, Vector2i(100, 0))
	else:
		settlement.buildings.add_levels(built[0], 1)
	return true


func _fits(cost: Dictionary[ResourceDef, float], storage: CampStorage) -> bool:
	return cost.keys().all(func(resource: ResourceDef) -> bool:
		return cost[resource] <= storage.get_capacity(resource))


func _get_knowledge_cost(discovery: DiscoveryDef) -> float:
	return discovery.cost.get(catalog.resources[&"knowledge"], 0.0)


func test_improving_everything_never_uses_up_gear_or_knowledge_by_itself() -> void:
	var kept := catalog.rules.buildings.kept_at_first
	check(kept.has(catalog.resources[&"knowledge"]), "knowledge")
	for resource: ResourceDef in catalog.resources.values():
		check(not resource.is_gear() or kept.has(resource), String(resource.id))
