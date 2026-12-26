class_name MarkerLayer extends MapLayer
## Outlines and highlights: where the mouse is, what is selected, what a building
## reaches and where something can be placed. Always on top, so a mountain never
## hides them.

const FLASH_SECONDS := 0.3
const THIN := 0.05
const THICK := 0.09

var hovered: Variant = null: # Vector2i, or null.
	set(value):
		hovered = value
		forget()
var selected: Variant = null: # Vector2i, or null.
	set(value):
		selected = value
		forget()
var placeable: Array[Vector2i] = []:
	set(value):
		placeable = value
		forget()
var reached: Array[Vector2i] = []:
	set(value):
		reached = value
		forget()

# Opacity of the white flash on each hex, fading to zero.
var _flashes: Dictionary[Vector2i, float] = {}


func flash(hex: Vector2i, opacity: float) -> void:
	_flashes[hex] = maxf(opacity, _flashes.get(hex, 0.0))


func _process(delta: float) -> void:
	for hex: Vector2i in _flashes.keys():
		_flashes[hex] -= delta / FLASH_SECONDS
		if _flashes[hex] <= 0.0:
			_flashes.erase(hex)
		forget()
	super(delta)


func _watch() -> void:
	_flashes.clear()


func _add_all() -> void:
	for hex in placeable:
		add(_library.get_plain(_make_fill), at(hex), _style.placeable)
	for hex in reached:
		add(_library.get_plain(_make_thin_outline), at(hex), _style.in_reach)
	for hex in _flashes:
		add(_library.get_plain(_make_fill), at(hex), Color(Color.WHITE, _flashes[hex]))
	if selected != null:
		add(_library.get_plain(_make_thick_outline), at(selected), _style.selected)
	if hovered != null:
		add(_library.get_plain(_make_thin_outline), at(hovered), _style.hovered)


static func _make_fill() -> ArrayMesh:
	return _make_ring(0.9, 0.0)


static func _make_thin_outline() -> ArrayMesh:
	return _make_ring(0.96, 0.96 - THIN)


static func _make_thick_outline() -> ArrayMesh:
	return _make_ring(0.98, 0.98 - THICK)


# Flat, between two sizes of hex.
static func _make_ring(outside: float, inside: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color.WHITE)
	surface.set_normal(Vector3.UP)
	var outer := HexMath.corners(Vector2.ZERO, outside)
	var inner := HexMath.corners(Vector2.ZERO, inside)
	for i in 6:
		var next := (i + 1) % 6
		for point: Vector2 in [outer[i], outer[next], inner[next], outer[i], inner[next], inner[i]]:
			surface.add_vertex(Vector3(point.x, 0.03, point.y))
	surface.set_material(preload("res://map/models/marker_material.tres"))
	return surface.commit()
