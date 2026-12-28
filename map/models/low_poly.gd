class_name LowPoly extends RefCounted
## Builds a simple model out of blocks, in code: call the shapes one after the
## other, then [method build]. Every face has one flat colour. Sizes are in hexes:
## a hex is 1.0 from its middle to a corner, and the ground lies at y = 0.

const MATERIAL := preload("res://map/models/low_poly_material.tres")

## Moves, turns or resizes everything added from now on.
var place := Transform3D.IDENTITY

var _surface := SurfaceTool.new()
# A point inside the shape being made. Faces look away from it.
var _inside := Vector3.ZERO


func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func build(material: Material = MATERIAL) -> ArrayMesh:
	_surface.set_material(material)
	return _surface.commit()


## A round or many-sided block, from [param bottom] wide to [param top] wide. With a
## top of 0.0 it ends in a point.
func prism(at: Vector3, bottom: float, top: float, height: float, sides: int, color: Color,
		turn := 0.0, lid := Color.TRANSPARENT) -> LowPoly:
	_inside = at + Vector3(0.0, height * 0.3, 0.0)
	var low := _circle(at, bottom, sides, turn)
	if top <= 0.0:
		for i in sides:
			_triangle(low[i], low[(i + 1) % sides], at + Vector3(0.0, height, 0.0), color)
		return self
	var high := _circle(at + Vector3(0.0, height, 0.0), top, sides, turn)
	for i in sides:
		var next := (i + 1) % sides
		_quad(low[i], low[next], high[next], high[i], color)
	for i in range(1, sides - 1):
		_triangle(high[0], high[i], high[i + 1], color if lid.a == 0.0 else lid)
	return self


## Stands on [param at], turned around its middle.
func box(at: Vector3, size: Vector3, color: Color, turn := 0.0) -> LowPoly:
	_inside = at + Vector3(0.0, size.y * 0.5, 0.0)
	var low := _rectangle(at, size, turn)
	var high := _rectangle(at + Vector3(0.0, size.y, 0.0), size, turn)
	for i in 4:
		_quad(low[i], low[(i + 1) % 4], high[(i + 1) % 4], high[i], color)
	_quad(high[0], high[1], high[2], high[3], color)
	return self


## A roof with its ridge from left to right, or a tent.
func gable(at: Vector3, size: Vector3, color: Color, ends: Color, turn := 0.0) -> LowPoly:
	_inside = at + Vector3(0.0, size.y * 0.3, 0.0)
	var low := _rectangle(at, size, turn)
	var ridge := Basis(Vector3.UP, turn) * Vector3(size.x * 0.5, 0.0, 0.0)
	var top := at + Vector3(0.0, size.y, 0.0)
	_quad(low[0], low[1], top + ridge, top - ridge, color)
	_quad(low[3], low[2], top + ridge, top - ridge, color)
	_triangle(low[0], low[3], top - ridge, ends)
	_triangle(low[1], low[2], top + ridge, ends)
	return self


## Walls, a roof and a door towards the player.
func house(at: Vector3, size: Vector3, wall: Color, roof: Color, turn := 0.0) -> LowPoly:
	box(at, size, wall, turn)
	gable(at + Vector3(0.0, size.y, 0.0),
			Vector3(size.x * 1.18, size.y * 0.75, size.z * 1.25), roof, wall, turn)
	var front := Basis(Vector3.UP, turn) * Vector3(0.0, 0.0, size.z * 0.5)
	return box(at + front, Vector3(size.x * 0.2, size.y * 0.62, 0.02), MapPalette.DOOR, turn)


## A mountain top or boulder with uneven sides. Its tip can have its own colour.
func crag(at: Vector3, radius: float, height: float, color: Color, tip: Color,
		random: RandomNumberGenerator, sides := 6) -> LowPoly:
	_inside = at + Vector3(0.0, height * 0.2, 0.0)
	var peak := at + Vector3(0.0, height, 0.0)
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides + random.randf_range(-0.2, 0.2)
		low.append(at + Vector3(cos(angle), 0.0, sin(angle))
				* radius * random.randf_range(0.88, 1.1))
		high.append(low[i].lerp(peak, 0.62)
				+ Vector3(0.0, random.randf_range(-0.05, 0.05) * height, 0.0))
	for i in sides:
		var next := (i + 1) % sides
		_quad(low[i], low[next], high[next], high[i], color)
		_triangle(high[i], high[next], peak, tip)
	return self


static func _circle(at: Vector3, radius: float, sides: int, turn: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in sides:
		var angle := turn + TAU * i / sides
		points.append(at + Vector3(cos(angle), 0.0, sin(angle)) * radius)
	return points


# Back left, back right, front right, front left.
static func _rectangle(at: Vector3, size: Vector3, turn: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		points.append(at + Basis(Vector3.UP, turn)
				* Vector3(corner.x * size.x * 0.5, 0.0, corner.y * size.z * 0.5))
	return points


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_triangle(a, b, c, color)
	_triangle(a, c, d, color)


func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	# Godot shows the side from which the corners run clockwise.
	var corners: Array[Vector3] = [place * a, place * b, place * c]
	var normal := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	if normal.dot((corners[0] + corners[1] + corners[2]) / 3.0 - place * _inside) < 0.0:
		normal = -normal
		corners = [corners[0], corners[2], corners[1]]
	for corner in corners:
		_surface.set_color(color)
		_surface.set_normal(normal)
		_surface.add_vertex(corner)
