extends Node3D
## Shows any model of the game in its own light, also those that take weeks of play to
## see. Open model_viewer.tscn and press F6. The camera moves as in the game.

const MADE_COLOR := Color("9fd48a")
const GROUND := Color("93ab6c")
## These are in place of the ground.
const WHOLE_HEXES: Array[String] = ["land/ground", "land/water", "land/ice", "land/fog",
		"land/earth"]
const LAND_RADIUS := 4
const START_DISTANCE := 11.0

var _files := ModelFiles.new()
var _library := ModelLibrary.new(_files)
var _catalog := Catalog.load_all()
var _names := ModelNames.get_all(_catalog)
# Only while it is on screen.
var _batch: ModelBatch

@onready var _map_view: MapView = $MapView
@onready var _search: LineEdit = %Search
@onready var _list: ItemList = %List
@onready var _about: Label = %About
@onready var _simple_button: CheckButton = %SimpleButton
@onready var _color_button: ColorPickerButton = %ColorButton
@onready var _turn: HSlider = %Turn


func _ready() -> void:
	_map_view.camera.distance = START_DISTANCE
	_map_view.camera.bounds = Rect2(-5, -5, 10, 10)
	_search.text_changed.connect(func(_text: String) -> void: _fill_list())
	_list.item_selected.connect(func(_index: int) -> void: _show())
	_simple_button.toggled.connect(func(_is_on: bool) -> void: _show())
	_color_button.color_changed.connect(func(_color: Color) -> void: _show())
	_turn.value_changed.connect(func(_value: float) -> void: _show())
	_fill_list()


## Shows one from the list.
func pick(model_name: String) -> void:
	for i in _list.item_count:
		if _list.get_item_text(i) == model_name:
			_list.select(i)
			_list.ensure_current_is_visible()
	_show()


func _fill_list() -> void:
	_list.clear()
	var names := _names.keys()
	names.sort()
	for model_name: String in names:
		if not _search.text.is_empty() and not model_name.contains(_search.text.to_lower()):
			continue
		var index := _list.add_item(model_name)
		if _get_made(model_name) != null:
			_list.set_item_custom_fg_color(index, MADE_COLOR)
	if _list.item_count > 0:
		_list.select(0)
		_show()


func _show() -> void:
	if _batch != null:
		_batch.queue_free()
	_batch = ModelBatch.new()
	add_child(_batch)
	if _list.get_selected_items().is_empty():
		return
	var model_name := _list.get_item_text(_list.get_selected_items()[0])
	var made := _get_made(model_name)
	var is_simple := made == null or _simple_button.button_pressed
	var model := _get_simple(model_name) if is_simple else made
	if model == null:
		_about.text = "Nothing to see yet"
		return
	var is_tinted := ModelNames.is_tinted(model_name)
	_color_button.visible = is_tinted
	_add_land(model_name)
	_batch.add(model, MapLayer.at(Vector2i.ZERO, deg_to_rad(_turn.value)),
			_color_button.color if is_tinted else Color.WHITE)
	_batch.show_all()
	_about.text = "%s, %d triangles" % [
			"Simple shape from code" if is_simple else "Your model", model.count_triangles()]


# Grass, with somebody in front and a few huts behind, to see how large it is.
func _add_land(model_name: String) -> void:
	for hex in HexMath.hexes_in_range(Vector2i.ZERO, LAND_RADIUS):
		if hex != Vector2i.ZERO or model_name not in WHOLE_HEXES:
			_batch.add(_library.get_plain(LandModels.ground), MapLayer.at(hex), GROUND)
	_batch.add(_library.get_plain(PlaceModels.person),
			Transform3D(Basis.IDENTITY, Vector3(0.25, 0, 1.15)), MoverLayer.CARRIER)
	var hut: BuildingDef = _catalog.buildings[&"hut"]
	for hex: Vector2i in [Vector2i(-2, 0), Vector2i(3, -1)]:
		_batch.add(_library.get_building(hut), MapLayer.at(hex))


func _get_made(model_name: String) -> MapModel:
	for file_name: String in [model_name + ModelNames.WHOLE_TILE, model_name]:
		if _files.has(file_name):
			return _files.find(file_name)[0]
	return null


func _get_simple(model_name: String) -> MapModel:
	var shapes := _names[model_name]
	return null if shapes.is_empty() else MapModel.from_mesh(shapes[0].call())
