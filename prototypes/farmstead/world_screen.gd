class_name WorldScreen extends CanvasLayer
## What stands around the map of the world: the way back, and a panel about the
## region the player picked. The map itself is a [WorldMapView].

signal scouts_sent(region: WorldRegion)
signal expedition_sent(plan: ExpeditionPlan, region: WorldRegion)
## The player wants to see one of the settlements.
signal settlement_picked(settlement: Settlement)
signal wagon_built
signal route_opened(from: Vector2i, to: Vector2i, resource: ResourceDef)
signal route_closed(route: TradeRoute)
signal explorers_sent(count: int, region: WorldRegion)
signal explorers_redirected(region: WorldRegion)
signal explorers_called_home
signal delvers_sent(people: int, region: WorldRegion)
signal delvers_called_home
signal delve_camp_ordered(region: WorldRegion)
signal delve_hold_switched(holds: bool)
signal attack_ordered(party: Party)
signal retreat_ordered(party: Party)
signal outpost_built(region: WorldRegion)
signal outpost_improved(outpost: Outpost)
signal outpost_redirected(outpost: Outpost)
signal megaproject_started(definition: MegaprojectDef, region: WorldRegion)
signal megaproject_picked(site: MegaprojectSite)
signal supply_wagon_added
signal supply_wagon_removed
signal supply_share_picked(share: float)
signal road_trade_switched(is_on: bool)
signal closed

const PANEL_WIDTH := 320.0
const FIGHT_MARGIN := 24.0
const TRADE_TAB := 0
const EXPEDITION_TAB := 1
const EXPLORER_TAB := 2
const OUTPOST_TAB := 3
const MEGAPROJECT_TAB := 4
const DELVE_TAB := 5

var _world: World
var _view: WorldMapView
var _selected: WorldRegion
var _title_label := Label.new()
var _details_label := Label.new()
var _status_label := Label.new()
var _send_button := Button.new()
var _visit_button := Button.new()
var _expedition_box := ExpeditionBox.new()
var _trade_box := TradeBox.new()
var _explorer_box := ExplorerBox.new()
var _outpost_box := OutpostBox.new()
var _megaproject_box := MegaprojectBox.new()
var _delve_box := DelveBox.new()
var _fight_box := FightBox.new()
var _tabs := TabContainer.new()
var _back_button := Button.new()


func setup(view: WorldMapView) -> void:
	_view = view
	visible = false
	_view.hex_clicked.connect(func(hex: Vector2i) -> void: select(_world.map.get_region(hex)))

	_back_button.text = "Back to the settlement (Esc)"
	_back_button.focus_mode = Control.FOCUS_NONE
	_back_button.position = Vector2(16.0, 16.0)
	_back_button.pressed.connect(close)
	add_child(_back_button)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -PANEL_WIDTH
	panel.mouse_entered.connect(_view.clear_hover)
	add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	margin.add_child(rows)
	_title_label.add_theme_font_size_override("font_size", 22)
	for button: Button in [_send_button, _visit_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.y = 36.0
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_visit_button.text = "Go to this settlement"
	_visit_button.pressed.connect(func() -> void:
		settlement_picked.emit(_world.get_settlement(_selected.hex)))
	_expedition_box.sent.connect(expedition_sent.emit)
	_trade_box.wagon_built.connect(wagon_built.emit)
	_trade_box.route_opened.connect(route_opened.emit)
	_trade_box.route_closed.connect(route_closed.emit)
	_trade_box.road_trade_switched.connect(road_trade_switched.emit)
	_megaproject_box.started.connect(megaproject_started.emit)
	_megaproject_box.work_picked.connect(megaproject_picked.emit)
	_megaproject_box.wagon_added.connect(supply_wagon_added.emit)
	_megaproject_box.wagon_removed.connect(supply_wagon_removed.emit)
	_megaproject_box.share_picked.connect(supply_share_picked.emit)
	_fight_box.attack_pressed.connect(attack_ordered.emit)
	_fight_box.home_pressed.connect(retreat_ordered.emit)
	_delve_box.sent.connect(delvers_sent.emit)
	_delve_box.called_home.connect(delvers_called_home.emit)
	_delve_box.camp_ordered.connect(delve_camp_ordered.emit)
	_delve_box.hold_switched.connect(delve_hold_switched.emit)
	_fight_box.mouse_entered.connect(_view.clear_hover)
	_fight_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_fight_box.offset_left = -(FightBox.WIDTH + PANEL_WIDTH) * 0.5
	_fight_box.offset_right = (FightBox.WIDTH - PANEL_WIDTH) * 0.5
	_fight_box.offset_top = -FIGHT_MARGIN
	_fight_box.offset_bottom = -FIGHT_MARGIN
	_fight_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_fight_box)
	_outpost_box.built.connect(outpost_built.emit)
	_outpost_box.improved.connect(outpost_improved.emit)
	_outpost_box.redirected.connect(outpost_redirected.emit)
	_explorer_box.sent.connect(explorers_sent.emit)
	_explorer_box.redirected.connect(explorers_redirected.emit)
	_explorer_box.called_home.connect(explorers_called_home.emit)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.add_child(_trade_box)
	_tabs.add_child(_expedition_box)
	_tabs.add_child(_explorer_box)
	_tabs.add_child(_outpost_box)
	_tabs.add_child(_megaproject_box)
	_tabs.add_child(_delve_box)
	_tabs.set_tab_title(TRADE_TAB, "Trade")
	_tabs.set_tab_title(EXPEDITION_TAB, "Settle")
	_tabs.set_tab_title(EXPLORER_TAB, "Explore")
	_tabs.set_tab_title(OUTPOST_TAB, "Outpost")
	_tabs.set_tab_title(MEGAPROJECT_TAB, "Build")
	_tabs.set_tab_title(DELVE_TAB, "Delve")
	_send_button.pressed.connect(func() -> void: scouts_sent.emit(_selected))
	for label: Label in [_details_label, _status_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for child: Control in [_title_label, _details_label, _visit_button, _send_button,
			_status_label, _tabs]:
		rows.add_child(child)


func open(world: World) -> void:
	_world = world
	visible = true
	_view.set_shown(true)
	_view.show_hex_at(world.current.region if _selected == null else _selected.hex,
			_get_middle())
	refresh(world)


func close() -> void:
	if visible:
		visible = false
		_view.set_shown(false)
		closed.emit()


## Forgets what was picked on another world.
func show_world(world: World) -> void:
	_world = world
	_selected = null
	_view.selected_hex = null
	_view.show_world(world)
	_fight_box.show_world(world)


func select(region: WorldRegion) -> void:
	_selected = region
	if region.is_scouted and region.get_delve() != null \
			and _world.delves.is_known(_world.discoveries):
		_tabs.current_tab = DELVE_TAB
	_view.selected_hex = region.hex
	refresh(_world)


func refresh(world: World) -> void:
	_world = world
	if not visible:
		return
	_title_label.text = "The world" if _selected == null else _selected.get_title()
	_details_label.text = "Click a region to see what is known about it.\n\n" \
			+ "Move: WASD or middle mouse\nZoom: mouse wheel" if _selected == null \
			else RegionText.describe(
					_selected, _world.get_settlement(_selected.hex) != null,
					_selected.wonder != null and _world.projects.is_finished(_selected.wonder)) \
					+ RegionText.describe_callings(_world, _selected)
	# Buttons are shown in one go: hiding one for a moment would cancel a click on it.
	_visit_button.visible = _selected != null and _world.current.region != _selected.hex \
			and _world.get_settlement(_selected.hex) != null
	_refresh_scouts()
	_refresh_tabs()


## Forgets what was packed, once it is on its way.
func clear_plan() -> void:
	_expedition_box.clear()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _refresh_scouts() -> void:
	var scouting := _world.scouting
	var can_go := scouting.get_reach() > 0 and scouting.target == null and _selected != null \
			and not _selected.is_scouted and not _selected.kind.is_sea()
	var way: Array[Vector2i] = []
	if can_go:
		way = scouting.get_way(_selected, _world.current.region)
	elif _selected != null and _world.expeditions.is_known():
		way = _world.expeditions.get_way(_world.current.region, _selected)
	_view.way = way
	var distance := way.size() - 1 if can_go else 0
	var steps := distance if distance <= scouting.get_reach() else 0
	_send_button.visible = steps > 0
	if steps > 0:
		_send_button.text = "Send scouts for %s" % CostText.cost(scouting.get_cost(steps))
		_send_button.disabled = not scouting.can_send(_selected, _world.current)
		_status_label.text = "They are back in %s, also while the game is closed." \
				% RegionText.duration(scouting.get_seconds(steps))
	else:
		_status_label.text = _get_hint(can_go, distance)
	_status_label.visible = not _status_label.text.is_empty()


# Trade where there are settlements, expeditions where people can go, explorers always.
func _refresh_tabs() -> void:
	var expeditions := _world.expeditions
	var can_trade := _world.trade.is_known() and (_selected == null
			or _world.get_settlement(_selected.hex) != null)
	var can_go := _selected != null and expeditions.is_known() and expeditions.journey == null \
			and _world.outposts.get_at(_selected.hex) == null \
			and not expeditions.get_way(_world.current.region, _selected).is_empty()
	var can_explore := _world.explorers.is_known()
	var has_outposts := _world.outposts.is_known() and (_selected == null
			or _world.get_settlement(_selected.hex) == null)
	var can_build := _world.megaprojects.is_known()
	var can_delve := _world.delves.is_known(_world.discoveries)
	_tabs.visible = can_trade or can_go or can_explore or has_outposts or can_build
	_tabs.set_tab_hidden(TRADE_TAB, not can_trade)
	_tabs.set_tab_hidden(EXPEDITION_TAB, not can_go)
	_tabs.set_tab_hidden(EXPLORER_TAB, not can_explore)
	_tabs.set_tab_hidden(OUTPOST_TAB, not has_outposts)
	_tabs.set_tab_hidden(MEGAPROJECT_TAB, not can_build)
	_tabs.set_tab_hidden(DELVE_TAB, not can_delve)
	# None is chosen after both were hidden.
	if _tabs.visible and _tabs.current_tab == -1:
		_tabs.current_tab = EXPLORER_TAB if can_explore \
				else TRADE_TAB if can_trade else EXPEDITION_TAB if can_go else OUTPOST_TAB
	if can_trade:
		_trade_box.refresh(_world, _selected)
	if can_go:
		_expedition_box.refresh(_world, _selected)
	if can_explore:
		_explorer_box.refresh(_world, _selected)
	if has_outposts:
		_outpost_box.refresh(_world, _selected)
	if can_build:
		_megaproject_box.refresh(_world, _selected)
	if can_delve:
		_delve_box.refresh(_world, _selected)


# What to say when no scouts can be sent. [param has_target] means they could leave for
# there, but not on this way.
func _get_hint(has_target: bool, distance: int) -> String:
	var scouting := _world.scouting
	var lines := PackedStringArray()
	if _world.expeditions.journey != null:
		lines.append(_describe_journey("Your wagons", _world.expeditions.journey, "There"))
	if scouting.journey != null:
		lines.append(_describe_journey("Your scouts", scouting.journey, "Back"))
	if not lines.is_empty():
		return "\n\n".join(lines)
	var gate := _world.catalog.rules.world.gate
	if scouting.get_reach() == 0:
		return ("Nobody can leave yet. That takes the %s, which can be built in your "
				+ "settlement. Scouts can go as soon as its first stage is done.") \
				% gate.display_name
	if distance > scouting.get_reach():
		return "Too far for now: %s regions. Scouts can go %s until more of the %s stands." \
				% [distance, scouting.get_reach(), gate.display_name]
	if has_target:
		return "There is no way there" \
				+ (" yet." if scouting.has_boats() else " without boats.")
	return "" if _selected != null \
			else "Pick a region to send scouts there. They look around on the whole way."


func _describe_journey(who: String, journey: Journey, arrival: String) -> String:
	return "%s are on their way to %s. %s in %s, also while the game is closed." % [who,
			_world.map.get_region(journey.get_target()).get_title(), arrival,
			RegionText.duration(journey.seconds_left)]


# Of the part that no panel covers.
func _get_middle() -> Vector2:
	var view_size := get_viewport().get_visible_rect().size
	return Vector2((view_size.x - PANEL_WIDTH) * 0.5, view_size.y * 0.5)
