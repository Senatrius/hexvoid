class_name TradeBox extends VBoxContainer
## The wagons there are and the trade routes of a region, or all of them. With another
## settlement picked, new routes to and from it can be opened.

signal wagon_built
signal route_opened(from: Vector2i, to: Vector2i, resource: ResourceDef)
signal route_closed(route: TradeRoute)
signal road_trade_switched(is_on: bool)

var build_button := Button.new()
var direction_choice := OptionButton.new()
var goods_choice := OptionButton.new()
var open_button := Button.new()

var road_tick := TickBox.new()

var _wagons_label := Label.new()
var _new_route := VBoxContainer.new()
var _list := VBoxContainer.new()
var _empty_label := Label.new()
var _rows: Dictionary[TradeRoute, RouteRow] = {}
var _trade: TradeRoutes
# The settlement on screen and the picked one.
var _here: Vector2i
var _there: Vector2i
var _goods: Array[ResourceDef] = []


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	add_child(_wagons_label)
	build_button.pressed.connect(wagon_built.emit)
	add_child(build_button)
	road_tick.text = "Free wagons trade by themselves between settlements with a road"
	road_tick.add_theme_font_size_override("font_size", 14)
	road_tick.toggled.connect(road_trade_switched.emit)
	add_child(road_tick)
	open_button.text = "Open a trade route"
	open_button.pressed.connect(func() -> void:
		route_opened.emit(_get_from(), _get_to(), _goods[goods_choice.selected]))
	for index in 2:
		direction_choice.add_item("")
	for control: Control in [direction_choice, goods_choice, open_button]:
		_new_route.add_child(control)
	add_child(_new_route)
	for button: Button in [build_button, direction_choice, goods_choice, open_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 14)
	build_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 90.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(_empty_label)
	scroll.add_child(_list)
	add_child(scroll)


## [param region] is the picked one, or null for every route there is.
func refresh(world: World, region: WorldRegion) -> void:
	_trade = world.trade
	_wagons_label.text = "Wagons: %d, %d of them free" % [world.wagons.count,
			_trade.get_free_wagons()]
	if _trade.count_automatic() > 0:
		_wagons_label.text += ", %d on the road by themselves" % _trade.count_automatic()
	road_tick.visible = world.road_trade.is_possible(world)
	road_tick.set_pressed_no_signal(world.road_trade.is_on)
	build_button.text = "Build a wagon (%s)" % CostText.cost(world.wagons.get_cost())
	build_button.disabled = not world.current.storage.can_pay(world.wagons.get_cost())
	_new_route.visible = region != null and region.hex != world.current.region
	if _new_route.visible:
		_refresh_new_route(world, region)
	var routes := _trade.get_set_up() if region == null else _trade.get_routes_of(region.hex)
	_empty_label.visible = routes.is_empty()
	_empty_label.text = "No trade routes yet. Pick another settlement to open one." \
			if not _new_route.visible else "No trade routes here yet."
	_refresh_rows(world, routes)


func _refresh_new_route(world: World, region: WorldRegion) -> void:
	_here = world.current.region
	_there = region.hex
	var here_name := world.get_settlement_name(world.current)
	_set_item_text(0, "From %s to %s" % [here_name, region.get_title()])
	_set_item_text(1, "From %s to %s" % [region.get_title(), here_name])
	var from := world.get_settlement(_get_from()).storage
	var goods := world.catalog.get_wares().filter(func(resource: ResourceDef) -> bool:
		return from.stocked.has(resource.id))
	# Only when something changed, or an open list would close.
	if goods != _goods:
		var picked := _goods[goods_choice.selected] if goods_choice.selected >= 0 else null
		_goods = goods
		goods_choice.clear()
		for resource in goods:
			goods_choice.add_item(resource.display_name)
		goods_choice.selected = maxi(goods.find(picked), 0) if not goods.is_empty() else -1
	open_button.disabled = goods_choice.selected < 0 or not _trade.can_open(
			_get_from(), _get_to(), _goods[goods_choice.selected])


func _refresh_rows(world: World, shown: Array[TradeRoute]) -> void:
	for route: TradeRoute in _rows.keys():
		if not world.trade.routes.has(route):
			_rows[route].queue_free()
			_rows.erase(route)
	for route in world.trade.get_set_up():
		if not _rows.has(route):
			_rows[route] = _make_row(route)
		_rows[route].visible = shown.has(route)
		if _rows[route].visible:
			_rows[route].refresh(world, route)


func _make_row(route: TradeRoute) -> RouteRow:
	var row := RouteRow.new()
	row.wagon_added.connect(func() -> void: _trade.add_wagon(route))
	row.wagon_removed.connect(func() -> void: _trade.remove_wagon(route))
	row.fill_picked.connect(func(share: float) -> void: route.fill_share = share)
	row.closed.connect(func() -> void: route_closed.emit(route))
	_list.add_child(row)
	return row


func _set_item_text(index: int, text: String) -> void:
	if direction_choice.get_item_text(index) != text:
		direction_choice.set_item_text(index, text)


func _get_from() -> Vector2i:
	return _here if direction_choice.selected == 0 else _there


func _get_to() -> Vector2i:
	return _there if direction_choice.selected == 0 else _here
