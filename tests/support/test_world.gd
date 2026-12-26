class_name TestWorld extends RefCounted
## A small flat world with a settlement in the middle, for tests that need more than
## one system. Set up [member data], [member terrain] and [member layout] first,
## then call [method start].

const TICK := 0.05
const CAMP := Vector2i.ZERO
const FIELD := Vector2i(3, 0)

var data := TestData.new()
var terrain := TerrainMap.new()
var layout := StartingLayout.new()
var world: World
var settlement: Settlement


func _init(radius := 8) -> void:
	for hex in HexMath.hexes_in_range(CAMP, radius):
		terrain.soil[hex] = TerrainMap.Soil.NORMAL
		terrain.ground[hex] = TerrainMap.Ground.SOIL
	layout.settlement_hex = CAMP
	layout.field_hex = FIELD


## Puts a forest on every one of [param hexes].
func with_forests(hexes: Array[Vector2i]) -> TestWorld:
	for hex in hexes:
		terrain.forests[hex] = true
	return self


## Puts an already explored deposit there.
func with_deposit(hex: Vector2i, id: StringName) -> TestWorld:
	terrain.soil.erase(hex)
	terrain.mountains[hex] = true
	terrain.ground[hex] = TerrainMap.Ground.ROCK
	layout.deposits[hex] = data.resource(id)
	return self


## Puts a river or lake on every one of [param hexes].
func with_water(hexes: Array[Vector2i]) -> TestWorld:
	for hex in hexes:
		terrain.soil.erase(hex)
		terrain.water[hex] = true
	return self


func with_landmark(hex: Vector2i, landmark: LandmarkDef) -> TestWorld:
	layout.landmarks[hex] = landmark
	return self


func start() -> TestWorld:
	world = World.start_new(terrain, layout, data.catalog, 1)
	settlement = world.current
	for hex in layout.deposits:
		settlement.map.explored_caves[hex] = true
	return self


func give(by_id: Dictionary) -> TestWorld:
	settlement.storage.add_all(data.amounts(by_id))
	return self


func get_amount(id: StringName) -> float:
	return settlement.storage.get_amount(id)


## Puts a building there without paying or asking.
func put(id: StringName, hex: Vector2i, workers := 0) -> BuildingInstance:
	var building := settlement.buildings.build(data.building(id), hex)
	building.worker_count = workers
	settlement.workforce.count += workers
	return building


func plant(hexes: Array[Vector2i]) -> void:
	for hex in hexes:
		settlement.land.plant(data.tile(&"field"), hex)


## Runs one system, or anything else that has a tick.
static func advance(system: Object, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		system.call(&"tick", TICK)
