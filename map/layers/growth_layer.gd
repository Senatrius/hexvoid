class_name GrowthLayer extends MapLayer
## Fields, forests, and the stones and sand that are gathered. They grow and shrink
## with what is there, so each one is looked after separately.

const SECONDS_BETWEEN_LOOKS := 0.1
## Smaller differences can't be seen.
const SMALLEST_CHANGE := 0.02
## Share of the rocky and sandy land that shows a few stones when nobody works it.
const LOOSE_STONES := 0.3

class Growth:
	var tile: TileDef
	var hex: Vector2i
	var model: MapModel
	var number := 0
	var shown_amount := 0.0

var _growing: Array[Growth] = []
var _seconds := 0.0


func _process(delta: float) -> void:
	super(delta)
	_seconds += delta
	if _seconds < SECONDS_BETWEEN_LOOKS or _world == null:
		return
	_seconds = 0.0
	for growth in _growing:
		var amount := _settlement.land.get_amount(growth.tile, growth.hex)
		if absf(amount - growth.shown_amount) > SMALLEST_CHANGE:
			growth.shown_amount = amount
			change(growth.model, growth.number, _get_place(growth), _get_color(growth))


func _watch() -> void:
	_connections.add(_map.sight_grew, forget)
	_connections.add(_settlement.land.changed, forget)
	_connections.add(_settlement.buildings.changed, forget)


func _add_all() -> void:
	_growing.clear()
	for tile in _settlement.land.tiles:
		# What holds several harvests, such as game and fish, only shows when pointed at.
		if tile.capacity > 1:
			continue
		for hex in _settlement.land.get_hexes(tile):
			if _map.revealed.has(hex) and _settlement.buildings.get_at(hex) == null \
					and not _map.landmarks.has(hex) and not _map.ruins.has(hex) \
					and not _map.project_hexes.has(hex):
				_add_growth(tile, hex)


func _add_growth(tile: TileDef, hex: Vector2i) -> void:
	if tile.origin == TileDef.Origin.PLANTED and tile.map_model == null:
		add(_library.get_plain(LandModels.paving), at(hex), _style.tilled)
	elif tile.origin in [TileDef.Origin.ROCKS, TileDef.Origin.SANDS] \
			and _settlement.land.get_gatherers(tile, hex).is_empty():
		if vary(hex) % 100 < LOOSE_STONES * 100.0:
			add(_library.get_heaps(vary(hex)), at(hex, some_turn(hex), Vector3.ONE * 0.7),
					_get_heap_color(tile))
		return
	if tile.origin == TileDef.Origin.FORESTS:
		_add_shade(hex)
	var growth := Growth.new()
	growth.tile = tile
	growth.hex = hex
	growth.model = _library.get_tile(tile, vary(hex),
			TerrainMap.is_cold(_map.terrain.get_climate(hex)))
	growth.shown_amount = _settlement.land.get_amount(tile, hex)
	growth.number = add(growth.model, _get_place(growth), _get_color(growth))
	_growing.append(growth)


func _get_place(growth: Growth) -> Transform3D:
	var amount := growth.shown_amount
	match growth.tile.origin:
		TileDef.Origin.PLANTED:
			# Crops stand in rows, all in the same direction.
			return at(growth.hex, 0.0, Vector3(1.0, lerpf(0.03, 0.2, amount)
					if growth.tile.map_model == null else lerpf(0.15, 1.0, amount), 1.0))
		TileDef.Origin.FORESTS:
			var width := lerpf(0.85, 1.0, amount)
			return at(growth.hex, some_turn(growth.hex), Vector3(width, lerpf(0.25, 1.0, amount), width))
	return at(growth.hex, some_turn(growth.hex), Vector3.ONE * lerpf(0.35, 1.2, amount))


func _get_color(growth: Growth) -> Color:
	match growth.tile.origin:
		TileDef.Origin.PLANTED:
			return (_style.sprouts * _get_look(growth.hex).plants).lerp(
					growth.tile.map_color, growth.shown_amount)
		TileDef.Origin.ROCKS, TileDef.Origin.SANDS:
			return _get_heap_color(growth.tile)
		TileDef.Origin.FORESTS:
			return _get_look(growth.hex).plants
	return Color.WHITE


# Lighter than the ground, which has nearly the same colour.
static func _get_heap_color(tile: TileDef) -> Color:
	return tile.map_color.lightened(0.25)
