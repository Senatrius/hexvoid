class_name MapLayer extends ModelBatch
## One kind of thing on the map. Drawn once and kept, until something it shows
## changes: a layer connects what matters to it to [method forget]. Only reads the
## game. Can be told to show another settlement at any time.

var _world: World
var _settlement: Settlement
var _map: RegionMap
var _library: ModelLibrary
var _style: MapStyle
var _is_old := false
# To whatever is on screen now.
var _connections := Connections.new()


func setup(library: ModelLibrary, style: MapStyle) -> void:
	_library = library
	_style = style


func show_world(world: World) -> void:
	_world = world
	_settlement = world.current
	_map = world.current.map
	_connections.clear()
	_watch()
	forget()


## Has everything drawn again before the next frame. Cheap to call often.
func forget() -> void:
	_is_old = true


func _process(_delta: float) -> void:
	if _is_old and _world != null:
		_is_old = false
		clear()
		_add_all()
		show_all()


## Connects what the layer depends on, through [member _connections].
func _watch() -> void:
	pass


## Adds every model. Overridden by each layer.
func _add_all() -> void:
	pass


## A soft shadow under whatever stands on a hex.
func _add_shade(hex: Vector2i) -> void:
	add(_library.get_plain(LandModels.shade), at(hex))


## Where something on a hex goes. [param size] can differ from side to side.
static func at(hex: Vector2i, turn := 0.0, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(size), get_center(hex))


static func get_center(hex: Vector2i) -> Vector3:
	var point := HexMath.to_pixel(hex, 1.0)
	return Vector3(point.x, 0.0, point.y)


## Turns the front of something on one hex towards another.
static func get_turn(from: Vector2i, to: Vector2i) -> float:
	var way := get_center(to) - get_center(from)
	return atan2(way.x, way.z)


## Which sides of a hex of water have land behind them, for the opacity of its
## colour: water_material.gdshader reads one bit for each side from it.
static func get_shore_mask(hex: Vector2i, is_shore: Callable) -> float:
	var mask := 0
	for i in HexMath.NEIGHBOR_OFFSETS.size():
		if is_shore.call(hex + HexMath.NEIGHBOR_OFFSETS[i]):
			mask |= 1 << i
	return mask / 63.0


# How the climate there changes colours.
func _get_look(hex: Vector2i) -> ClimateLook:
	return _style.get_climate_look(_map.terrain.get_climate(hex))


## Any number, but always the same one for a hex.
static func vary(hex: Vector2i) -> int:
	return absi(hash(hex))


## Turned so it still fits the hex.
static func some_turn(hex: Vector2i) -> float:
	return PI / 3.0 * (vary(hex) / 7 % 6)
