class_name LineChart extends Control
## Values over time with the present at the right edge. Point at it to read them.

## Told apart from each other and from the background also by people who see few colours.
const COLORS: Array[Color] = [Color("3987e5"), Color("d95926")]
const TEXT := Color("f2f2f2")
const DIM_TEXT := Color(1.0, 1.0, 1.0, 0.6)
const GRID := Color(1.0, 1.0, 1.0, 0.1)
const TIP_BACKGROUND := Color("14161a")
const SURFACE := Color("1d2026")
const FONT_SIZE := 12
const TITLE_SIZE := 14
const LEFT := 52.0
const RIGHT := 10.0
const TOP := 46.0
const BOTTOM := 20.0
const GRID_LINES := 2
const LINE_WIDTH := 2.0

var _title := ""
var _names: Array[String] = []
var _lines: Array[PackedFloat32Array] = []
var _seconds_per_point := 60.0
var _most_points := 60


func _init() -> void:
	custom_minimum_size.y = 170.0
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_exited.connect(queue_redraw)


## The names tell several lines apart, one needs none.
func setup(title: String, names: Array[String] = []) -> void:
	_title = title
	_names = names


## All of the same length, the latest value last.
func show_lines(lines: Array[PackedFloat32Array], seconds_per_point: float,
		most_points: int) -> void:
	_lines = lines
	_seconds_per_point = seconds_per_point
	_most_points = most_points
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		queue_redraw()


func _draw() -> void:
	_write(Vector2(0.0, 14.0), _title, TEXT, TITLE_SIZE)
	_draw_legend()
	var most := _get_round_up(_get_most())
	for i in GRID_LINES + 1:
		var value := most * i / GRID_LINES
		var y := _get_point(0, value, most).y
		draw_line(Vector2(LEFT, y), Vector2(size.x - RIGHT, y), GRID)
		draw_string(get_theme_default_font(), Vector2(0.0, y + 4.0), _format(value),
				HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 6.0, FONT_SIZE, DIM_TEXT)
	_write(Vector2(LEFT, size.y - 3.0), _get_age(_most_points - 1), DIM_TEXT)
	draw_string(get_theme_default_font(), Vector2(0.0, size.y - 3.0), "now",
			HORIZONTAL_ALIGNMENT_RIGHT, size.x - RIGHT, FONT_SIZE, DIM_TEXT)
	if _get_count() < 2:
		_write(Vector2(LEFT + 12.0, size.y * 0.5), "Not enough written down yet", DIM_TEXT)
		return
	for i in _lines.size():
		var points := PackedVector2Array()
		for index in _lines[i].size():
			points.append(_get_point(index, _lines[i][index], most))
		draw_polyline(points, COLORS[i], LINE_WIDTH, true)
	if Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		_draw_tip(most)


func _draw_legend() -> void:
	var x := LEFT
	for i in _names.size():
		draw_line(Vector2(x, 28.0), Vector2(x + 14.0, 28.0), COLORS[i], LINE_WIDTH)
		_write(Vector2(x + 20.0, 32.0), _names[i], TEXT)
		x += 34.0 + _get_width(_names[i])


# The values at the point nearest to the mouse.
func _draw_tip(most: float) -> void:
	var step := (size.x - LEFT - RIGHT) / (_most_points - 1)
	var from_right := roundi((size.x - RIGHT - get_local_mouse_position().x) / step)
	var index := clampi(_get_count() - 1 - from_right, 0, _get_count() - 1)
	var x := _get_point(index, 0.0, most).x
	draw_line(Vector2(x, TOP), Vector2(x, size.y - BOTTOM), DIM_TEXT)
	var texts := PackedStringArray([_get_age(_get_count() - 1 - index)])
	for i in _lines.size():
		var point := _get_point(index, _lines[i][index], most)
		draw_circle(point, 5.0, SURFACE)
		draw_circle(point, 4.0, COLORS[i])
		texts.append(_format(_lines[i][index]) if _names.is_empty()
				else "%s: %s" % [_names[i], _format(_lines[i][index])])
	var width := 0.0
	for text in texts:
		width = maxf(width, _get_width(text))
	var box := Rect2(x + 10.0, TOP, width + 16.0, texts.size() * 16.0 + 8.0)
	if box.end.x > size.x:
		box.position.x = x - 10.0 - box.size.x
	draw_rect(box, TIP_BACKGROUND)
	for i in texts.size():
		_write(box.position + Vector2(8.0, 16.0 * i + 16.0), texts[i],
				DIM_TEXT if i == 0 else TEXT)


# Points that are missing are at the left, before anything was written down.
func _get_point(index: int, value: float, most: float) -> Vector2:
	var step := (size.x - LEFT - RIGHT) / (_most_points - 1)
	return Vector2(size.x - RIGHT - (_get_count() - 1 - index) * step,
			lerpf(size.y - BOTTOM, TOP, value / most))


func _get_count() -> int:
	return 0 if _lines.is_empty() else _lines[0].size()


func _get_most() -> float:
	var most := 0.0
	for line in _lines:
		for value in line:
			most = maxf(most, value)
	return most


# To 1, 2 or 5 and zeros, so the numbers at the grid are easy to read.
static func _get_round_up(value: float) -> float:
	if value <= 0.0:
		return 1.0
	var power := pow(10.0, floorf(log(value) / log(10.0)))
	for factor: float in [1.0, 2.0, 5.0]:
		if value <= factor * power:
			return factor * power
	return 10.0 * power


func _get_age(points: int) -> String:
	var minutes := roundi(points * _seconds_per_point / 60.0)
	if minutes == 0:
		return "now"
	if minutes < 120:
		return "%d min ago" % minutes
	return "%d h ago" % roundi(minutes / 60.0) if minutes < 2880 \
			else "%d days ago" % roundi(minutes / 1440.0)


static func _format(value: float) -> String:
	return CostText.amount(value) if value >= 10.0 or is_zero_approx(value) \
			else str(snappedf(value, 0.1)).trim_suffix(".0")


func _write(at: Vector2, text: String, color: Color, font_size := FONT_SIZE) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			color)


func _get_width(text: String) -> float:
	return get_theme_default_font().get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
