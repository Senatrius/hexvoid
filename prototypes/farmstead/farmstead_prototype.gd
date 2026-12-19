extends Node2D
## Playable test of a young settlement: the opening unlocks each building in
## turn, huts make room for workers, craft buildings pay for research, and
## caves in the mountains become mines that feed refining. Most of the map is
## hidden until buildings stand close enough to see it.
## Connects FarmSim to the board and the side panels. No game rules live here.

enum Placing {
	NOTHING, FARMSTEAD, FARMLAND, LUMBER_CAMP, HUT, CRAFT_BUILDING, BETTER_BUILDING, STOREHOUSE,
	HUNTING_CABIN,
}

const SOIL_NAMES: Dictionary[TerrainMap.Soil, String] = {
	TerrainMap.Soil.POOR: "Poor soil",
	TerrainMap.Soil.NORMAL: "Normal soil",
	TerrainMap.Soil.RICH: "Rich soil",
	TerrainMap.Soil.FROZEN: "Frozen soil",
}

const SAVE_PATH := "user://settlement.json"
## Shorter absences are made up for without a message.
const MIN_AWAY_MESSAGE_SECONDS := 60.0

@export var balance: FarmBalance
## Number of hexes on a new map.
@export_range(61, 2000) var map_size := 1024

## How long the news of a found landmark stays in the hint.
const NOTICE_SECONDS := 20.0
var _sim: FarmSim
var _terrain: TerrainMap
var _layout: StartingLayout
var _hovered_hex: Variant = null # Vector2i, or null.
var _selected_hex: Variant = null # Vector2i of a building or field, or null.
var _placing := Placing.NOTHING
# When the simulation last ran, to notice gaps such as a sleeping computer.
var _last_tick_at := 0.0
var _known_hex_count := 0
# Which kind is being placed while _placing is CRAFT_BUILDING.
var _placing_definition: CraftBuildingDefinition
var _discovery_screen := DiscoveryScreen.new()
# Boxes at the top of the map, under the Discoveries button: news and visitors.
var _top_column := VBoxContainer.new()
# News of a found landmark, which hides itself.
var _notice_box := PanelContainer.new()
var _notice_label := Label.new()
var _notice_timer := Timer.new()
var _found_names: PackedStringArray = []
var _traveller_box := PanelContainer.new()
var _traveller_label := Label.new()
var _accept_button := Button.new()
var _send_away_button := Button.new()
var _craft_sections: Dictionary[CraftBuildingDefinition, CraftSection] = {}

@onready var _board: FarmBoardView = %Board
@onready var _camera: MapCamera = %Camera
@onready var _panel_fold_button: Button = %PanelFoldButton
@onready var _craft_fold_button: Button = %CraftFoldButton
@onready var _panel: PanelContainer = %Panel
@onready var _craft_panel: PanelContainer = %CraftPanel
@onready var _stocks_label: Label = %StocksLabel
@onready var _side_tabs: TabContainer = %SideTabs
@onready var _craft_tab: Control = %Crafts
@onready var _research_tab: Control = %Research
@onready var _discoveries_button: Button = %DiscoveriesButton
@onready var _building_tab: Control = %Building
@onready var _research_overview: ResearchOverview = %ResearchOverview
@onready var _buy_amount_picker: BuyAmountPicker = %BuyAmountPicker
@onready var _building_section: BuildingSection = %BuildingSection
@onready var _craft_rows: VBoxContainer = %CraftRows
@onready var _hint_label: Label = %HintLabel
@onready var _food_label: Label = %FoodLabel
@onready var _wood_label: Label = %WoodLabel
@onready var _counts_label: Label = %CountsLabel
@onready var _farmstead_button: Button = %FarmsteadButton
@onready var _farmland_button: Button = %FarmlandButton
@onready var _worker_button: Button = %WorkerButton
@onready var _camp_button: Button = %CampButton
@onready var _cabin_button: Button = %CabinButton
@onready var _hut_button: Button = %HutButton
@onready var _storehouse_button: Button = %StorehouseButton
@onready var _improve_button: Button = %ImproveButton
@onready var _hover_label: Label = %HoverLabel
@onready var _autosave_timer: Timer = %AutosaveTimer
@onready var _away_dialog: AcceptDialog = %AwayDialog
@onready var _restart_button: Button = %RestartButton
@onready var _new_map_button: Button = %NewMapButton


func _ready() -> void:
	_board.hex_clicked.connect(_on_hex_clicked)
	_board.hex_right_clicked.connect(_on_hex_right_clicked)
	_board.hover_changed.connect(_on_hover_changed)
	_panel.mouse_entered.connect(_board.clear_hover)
	_craft_panel.mouse_entered.connect(_board.clear_hover)
	_create_craft_sections()
	_research_overview.setup(balance.research, _on_research_bought)
	_make_top_boxes()
	# Last in the HUD, so it covers the map and both panels.
	_discovery_screen.setup(balance.discoveries, _describe_amounts)
	$Hud.add_child(_discovery_screen)
	_discovery_screen.closed.connect(_set_map_controls.bind(true))
	_discoveries_button.pressed.connect(_open_discoveries)
	_narrow_tabs()
	_discovery_screen.chosen.connect(func(discovery: DiscoveryDefinition) -> void:
		_sim.discover(discovery))
	_building_section.setup(balance.research, _on_research_bought)
	_building_section.worker_added.connect(
			func() -> void: _sim.assign_worker(_selected_hex))
	_building_section.worker_removed.connect(
			func() -> void: _sim.unassign_worker(_selected_hex))
	_building_section.improve_pressed.connect(
			func() -> void: _sim.improve(_selected_hex))
	_building_section.route_pressed.connect(_on_route_pressed)
	_building_section.upgrade_pressed.connect(
			func() -> void: _sim.buy_upgrades(_selected_hex, _buy_amount_picker.get_amount()))
	_buy_amount_picker.changed.connect(func() -> void:
		if _sim != null:
			_refresh())
	_building_section.demolish_confirmed.connect(
			func() -> void: _sim.demolish(_selected_hex))
	_farmstead_button.pressed.connect(_toggle_placing.bind(Placing.FARMSTEAD))
	_farmland_button.pressed.connect(_toggle_placing.bind(Placing.FARMLAND))
	_camp_button.pressed.connect(_toggle_placing.bind(Placing.LUMBER_CAMP))
	_cabin_button.pressed.connect(_toggle_placing.bind(Placing.HUNTING_CABIN))
	_hut_button.pressed.connect(_toggle_placing.bind(Placing.HUT))
	_storehouse_button.pressed.connect(_toggle_placing.bind(Placing.STOREHOUSE))
	_improve_button.pressed.connect(_toggle_placing.bind(Placing.BETTER_BUILDING))
	_worker_button.pressed.connect(func() -> void: _sim.hire_worker())
	_restart_button.pressed.connect(_start_settlement)
	_new_map_button.pressed.connect(_start_new_map)
	get_viewport().size_changed.connect(_refresh_panels)
	_panel_fold_button.toggled.connect(func(_is_folded: bool) -> void: _refresh_panels())
	_craft_fold_button.toggled.connect(func(_is_folded: bool) -> void: _refresh_panels())
	_autosave_timer.timeout.connect(_save)
	if not _load():
		_start_new_map()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save()


func _physics_process(delta: float) -> void:
	var now := Time.get_unix_time_from_system()
	if now - _last_tick_at > MIN_AWAY_MESSAGE_SECONDS:
		_catch_up(now - _last_tick_at)
	_last_tick_at = now
	_sim.tick(delta)
	# The countdown moves every frame, not only when something changes.
	if _sim.visits.current != null:
		_refresh_traveller_box()


func _unhandled_input(event: InputEvent) -> void:
	# Right-clicks on the grid arrive through the board; this one is beside it.
	var is_right_click: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT
	if event.is_action_pressed(&"camera_home"):
		_center_on_settlement()
		get_viewport().set_input_as_handled()
	elif _placing != Placing.NOTHING \
			and (is_right_click or event.is_action_pressed(&"ui_cancel")):
		_set_placing(Placing.NOTHING)
		get_viewport().set_input_as_handled()


func _start_new_map() -> void:
	var map_seed := randi()
	_terrain = TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO, map_size), map_seed)
	_layout = StartingLayout.generate(_terrain, map_seed, balance.minerals, balance.landmarks,
			balance.landmarks_per_map)
	_start_settlement()


## Starts over on the current map.
func _start_settlement() -> void:
	_show_settlement(FarmSim.new(_terrain, _layout, balance))
	_save()


func _show_settlement(sim: FarmSim) -> void:
	_sim = sim
	_sim.changed.connect(_refresh)
	_sim.landmark_found.connect(_on_landmark_found)
	_sim.traveller_changed.connect(_refresh_traveller_box)
	_last_tick_at = Time.get_unix_time_from_system()
	_board.show_farm(_sim, _terrain)
	_known_hex_count = 0
	_selected_hex = null
	_set_placing(Placing.NOTHING)
	# The window has its final size only after the first frame.
	_center_on_settlement.call_deferred()


func _save() -> void:
	SaveFile.write(SAVE_PATH, {
		"saved_at": Time.get_unix_time_from_system(),
		"terrain": _terrain.to_save_data(),
		"layout": _layout.to_save_data(),
		"settlement": _sim.to_save_data(),
	})


func _load() -> bool:
	var data := SaveFile.read(SAVE_PATH)
	if data.is_empty():
		return false
	if not data.has_all(["saved_at", "terrain", "layout", "settlement"]):
		SaveFile.set_aside(SAVE_PATH)
		return false
	_terrain = TerrainMap.from_save_data(data.terrain)
	_layout = StartingLayout.from_save_data(data.layout, balance)
	_show_settlement(FarmSim.from_save_data(data.settlement, _terrain, _layout, balance))
	_catch_up(Time.get_unix_time_from_system() - data.saved_at)
	return true


## Gives the settlement the time it missed and says what came of it.
func _catch_up(seconds_away: float) -> void:
	# The clock can also have been set back, which must not undo anything.
	var seconds := clampf(seconds_away, 0.0, balance.max_offline_hours * 3600.0)
	var before := _get_stocks()
	OfflineProgress.apply(_sim, seconds)
	_refresh()
	if seconds >= MIN_AWAY_MESSAGE_SECONDS:
		_away_dialog.dialog_text = _describe_absence(seconds, before, _get_stocks())
		_away_dialog.popup_centered()


## Everything the player collects, by name.
func _get_stocks() -> Dictionary[String, int]:
	var stocks: Dictionary[String, int] = {"Food": _sim.food, "Wood": _sim.wood}
	for mineral in balance.minerals:
		stocks[mineral.display_name] = _sim.get_mineral_count(mineral)
	for definition in balance.craft_buildings:
		stocks[definition.product_name] = _sim.get_product_count(definition)
	return stocks


func _describe_absence(seconds: float, before: Dictionary[String, int],
		after: Dictionary[String, int]) -> String:
	var minutes := floori(seconds / 60.0)
	var lines := PackedStringArray([
			"Your settlement worked for %d h %d min while you were away." % [
					floori(minutes / 60.0), minutes % 60]])
	for stock in after:
		if after[stock] != before[stock]:
			lines.append("%s: %+d" % [stock, after[stock] - before[stock]])
	if lines.size() == 1:
		lines.append("Nothing was produced. Assign workers to change that.")
	return "\n".join(lines)


func _set_placing(what: Placing) -> void:
	_placing = what
	_refresh()


func _create_craft_sections() -> void:
	for definition in balance.craft_buildings:
		var section := CraftSection.new()
		section.setup(definition)
		section.worker_added.connect(
				func() -> void: _sim.assign_craft_worker(definition))
		section.worker_removed.connect(
				func() -> void: _sim.unassign_craft_worker(definition))
		section.build_pressed.connect(_toggle_placing_craft_building.bind(definition))
		_craft_rows.add_child(section)
		_craft_sections[definition] = section


func _toggle_placing_craft_building(definition: CraftBuildingDefinition) -> void:
	var is_placing := _placing == Placing.CRAFT_BUILDING and _placing_definition == definition
	_placing_definition = definition
	_set_placing(Placing.NOTHING if is_placing else Placing.CRAFT_BUILDING)


func _toggle_placing(what: Placing) -> void:
	_set_placing(Placing.NOTHING if _placing == what else what)


func _refresh() -> void:
	_refresh_traveller_box()
	if _selected_hex != null and not _can_select(_selected_hex):
		_selected_hex = null
	var has_farmstead := not _sim.farmsteads.is_empty()
	_food_label.text = "Food: " + _describe_stock(&"food")
	_wood_label.text = "Wood: " + _describe_stock(&"wood")
	_wood_label.visible = _sim.wood > 0 or _sim.are_lumber_camps_unlocked
	_counts_label.text = _describe_settlement()
	_counts_label.visible = has_farmstead
	_hint_label.text = _get_hint()

	_refresh_placing_button(_farmstead_button, Placing.FARMSTEAD, "Farmstead",
			CostText.cost(_sim.get_farmstead_cost(), _sim.get_farmstead_wood_cost(),
					_sim.get_materials(ResearchDefinition.Place.FARMSTEADS)),
			_sim.can_afford_farmstead())
	_refresh_placing_button(_farmland_button, Placing.FARMLAND, "Farmland",
			CostText.cost(_sim.get_farmland_cost(), 0), _sim.can_buy_farmland())
	_refresh_placing_button(_camp_button, Placing.LUMBER_CAMP, "Lumber camp",
			CostText.cost(_sim.get_lumber_camp_cost(), _sim.get_lumber_camp_wood_cost(),
					_sim.get_materials(ResearchDefinition.Place.LUMBER_CAMPS)),
			_sim.can_afford_lumber_camp())
	_refresh_placing_button(_cabin_button, Placing.HUNTING_CABIN, "Hunter's cabin",
			CostText.cost(_sim.get_cabin_cost(), _sim.get_cabin_wood_cost(), {}),
			_sim.can_afford_cabin())
	_refresh_placing_button(_hut_button, Placing.HUT, "Hut",
			CostText.cost(_sim.get_hut_cost(), _sim.get_hut_wood_cost(),
					_sim.get_materials(ResearchDefinition.Place.HOMES)),
			_sim.can_afford_hut())
	_refresh_placing_button(_storehouse_button, Placing.STOREHOUSE, "Storehouse",
			CostText.cost(_sim.get_storehouse_cost(), _sim.get_storehouse_wood_cost()),
			_sim.can_afford_storehouse())
	var has_room := _sim.worker_count < _sim.get_housing()
	_worker_button.text = "Worker (%s)" % (
			CostText.cost(_sim.get_worker_cost(), 0) if has_room else "no room")
	_worker_button.disabled = not _sim.can_hire_worker()
	_farmland_button.visible = has_farmstead
	_worker_button.visible = has_farmstead
	_camp_button.visible = _sim.are_lumber_camps_unlocked
	_cabin_button.visible = _sim.are_cabins_unlocked()
	_hut_button.visible = _sim.are_huts_unlocked()
	_storehouse_button.visible = not _sim.huts.is_empty()
	_improve_button.visible = _sim.are_tiers_unlocked()
	_improve_button.text = "Cancel" if _placing == Placing.BETTER_BUILDING \
			else "Improve a building"
	_improve_button.disabled = _placing != Placing.BETTER_BUILDING \
			and _sim.get_improvable_hexes().is_empty()

	_refresh_panels()
	if _sim.revealed.size() != _known_hex_count:
		_known_hex_count = _sim.revealed.size()
		_camera.bounds = _board.get_revealed_rect()
	_stocks_label.text = _describe_stocks()
	var on_the_way := _sim.get_goods_on_the_way()
	if not on_the_way.is_empty():
		_stocks_label.text = "On the way: %s\n%s" % [
				_describe_amounts(on_the_way), _stocks_label.text]
	_stocks_label.visible = not _stocks_label.text.is_empty()
	for definition in _craft_sections:
		_craft_sections[definition].visible = _sim.is_craft_known(definition)
		_craft_sections[definition].refresh(_sim,
				_placing == Placing.CRAFT_BUILDING and _placing_definition == definition)

	_refresh_tabs()

	_board.placeable_hexes = _get_placeable_hexes()
	_board.selected_hex = _selected_hex
	_refresh_hover()


func _refresh_tabs() -> void:
	var affordable := balance.research.filter(_sim.can_buy_research).size()
	_set_tab(_craft_tab, "Crafts", _sim.are_craft_buildings_unlocked())
	var discoverable := balance.discoveries.filter(_sim.can_discover).size()
	_discoveries_button.visible = \
			_sim.get_knowledge() > 0 or balance.discoveries.any(_sim.is_discovered)
	_discoveries_button.text = "Discoveries" if discoverable == 0 \
			else "Discoveries (%d ready)" % discoverable
	_discovery_screen.refresh(_sim)
	_set_tab(_research_tab, "Research" if affordable == 0 else "Research %d" % affordable,
			balance.research.any(_sim.is_research_known))
	_set_tab(_building_tab, "Building", _selected_hex != null)
	var amount := _buy_amount_picker.get_amount()
	# Only matters where something has levels: research, or a workplace's upgrades.
	_buy_amount_picker.visible = balance.research.any(_sim.is_research_known) \
			or (_selected_hex != null and _sim.get_workplace(_selected_hex) != null)
	_research_overview.refresh(_sim, amount)
	if _selected_hex != null:
		_building_section.refresh(_sim, _selected_hex, amount, _describe_building(_selected_hex),
				_describe_upgrade(_selected_hex),
				"" if _sim.get_next_tier(_selected_hex) == null
				else _describe_next_tier(_selected_hex), _describe_demolition(_selected_hex),
				_describe_route(_selected_hex))


func _on_route_pressed() -> void:
	if _sim.craft_buildings.has(_selected_hex):
		_sim.route_suppliers_to(_selected_hex)
	else:
		_sim.set_sends_to_production(_selected_hex,
				not _sim.sends_to_production(_selected_hex))


# Empty where there is no switch; see BuildingSection.refresh.
func _describe_route(hex: Vector2i) -> String:
	if not _sim.is_routing_known():
		return ""
	if _sim.craft_buildings.has(hex):
		var count := _sim.get_routable_suppliers(hex).size()
		var supplied := _sim.get_suppliers(hex).size()
		var text := "Supplied by %d. " % supplied
		if count == 0:
			return "-%sNothing within %d hexes left to route here" % [text, balance.route_reach]
		return "%sRoute %d within %d hexes here" % [text, count, balance.route_reach]
	if not _sim.can_set_route(hex):
		return ""
	if not _sim.sends_to_production(hex):
		return "Sends to the camp. Press: to the nearest building that uses it"
	var target := _sim.get_route_target(hex)
	if target == FarmSim.NO_TARGET:
		return "Sends to production, but nothing uses it, so to the camp. Press: to the camp"
	return "Sends to the %s, the rest to the camp. Press: all to the camp" \
			% _sim.craft_buildings[target].definition.display_name.to_lower()


# Four tabs with counts only fit with less padding than the default theme's.
func _narrow_tabs() -> void:
	for style_name: StringName in [&"tab_selected", &"tab_unselected", &"tab_hovered",
			&"tab_disabled"]:
		var style := _side_tabs.get_theme_stylebox(style_name).duplicate()
		style.content_margin_left = 6.0
		style.content_margin_right = 6.0
		_side_tabs.add_theme_stylebox_override(style_name, style)


func _open_discoveries() -> void:
	_set_placing(Placing.NOTHING)
	_board.clear_hover()
	_set_map_controls(false)
	_discovery_screen.open(_sim)


# The map stays still behind the discovery screen.
func _set_map_controls(is_on: bool) -> void:
	_camera.set_process(is_on)
	_camera.set_process_unhandled_input(is_on)


func _set_tab(tab: Control, title: String, is_available: bool) -> void:
	var index := _side_tabs.get_tab_idx_from_control(tab)
	_side_tabs.set_tab_title(index, title)
	_side_tabs.set_tab_hidden(index, not is_available)
	# With every tab hidden none is chosen, and the panel would stay empty.
	if is_available and _side_tabs.current_tab == -1:
		_side_tabs.current_tab = index


func _select(hex: Vector2i) -> void:
	_selected_hex = hex
	_craft_fold_button.button_pressed = false
	_refresh()
	_side_tabs.current_tab = _side_tabs.get_tab_idx_from_control(_building_tab)


## Each fold button sits beside its panel, or in the corner once it is folded.
## The folded left one still shows what there is to spend.
func _refresh_panels() -> void:
	var is_folded := _panel_fold_button.button_pressed
	_panel.visible = not is_folded
	var stocks := _food_label.text
	if _wood_label.visible:
		stocks += "   " + _wood_label.text
	_panel_fold_button.text = stocks + "   >" if is_folded else "<"
	_panel_fold_button.reset_size()
	_panel_fold_button.position.x = 0.0 if is_folded else _panel.custom_minimum_size.x

	var are_crafts_folded := _craft_fold_button.button_pressed
	var has_crafts := _sim.are_craft_buildings_unlocked() or _selected_hex != null
	_craft_panel.visible = has_crafts and not are_crafts_folded
	_craft_fold_button.visible = has_crafts
	_craft_fold_button.text = "<   More" if are_crafts_folded else ">"
	_craft_fold_button.reset_size()
	_craft_fold_button.position.x = get_viewport_rect().size.x - _craft_fold_button.size.x \
			- (0.0 if are_crafts_folded else _craft_panel.custom_minimum_size.x)


func _refresh_placing_button(button: Button, what: Placing, label: String,
		cost: String, can_afford: bool) -> void:
	button.text = "Cancel placement" if _placing == what \
			else "%s (%s)" % [label, cost]
	button.disabled = _placing != what and not can_afford


func _get_placeable_hexes() -> Array[Vector2i]:
	match _placing:
		Placing.FARMSTEAD:
			return _sim.get_farmstead_sites()
		Placing.FARMLAND:
			return _sim.get_expansion_hexes()
		Placing.LUMBER_CAMP:
			return _sim.get_lumber_camp_sites()
		Placing.HUNTING_CABIN:
			return _sim.get_cabin_sites()
		Placing.HUT, Placing.STOREHOUSE:
			return _sim.get_village_sites()
		Placing.CRAFT_BUILDING:
			return _sim.get_craft_building_sites()
		Placing.BETTER_BUILDING:
			return _sim.get_improvable_hexes()
		_:
			return []


func _refresh_hover() -> void:
	_hover_label.text = _describe_hex(_hovered_hex)
	_board.reached_hexes = []
	if _hovered_hex == null:
		return
	if _is_farmstead_or_site(_hovered_hex):
		_board.reached_hexes = HexMath.hexes_in_range(_hovered_hex, _sim.get_farmstead_reach()).filter(
				func(hex: Vector2i) -> bool: return _sim.revealed.has(hex) and hex != _hovered_hex)
	elif _is_camp_or_site(_hovered_hex):
		_board.reached_hexes = _sim.get_forests_in_camp_reach(_hovered_hex)
	elif _is_cabin_or_site(_hovered_hex):
		_board.reached_hexes = _sim.get_hunting_grounds(_hovered_hex)


func _is_farmstead_or_site(hex: Vector2i) -> bool:
	return _sim.farmsteads.has(hex) \
			or (_placing == Placing.FARMSTEAD and _sim.can_place_farmstead(hex))


func _is_cabin_or_site(hex: Vector2i) -> bool:
	return _sim.hunting_cabins.has(hex) \
			or (_placing == Placing.HUNTING_CABIN and _sim.can_place_cabin(hex))


func _is_camp_or_site(hex: Vector2i) -> bool:
	return _sim.lumber_camps.has(hex) \
			or (_placing == Placing.LUMBER_CAMP and _sim.can_place_lumber_camp(hex))


func _make_top_boxes() -> void:
	_top_column.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_top_column.custom_minimum_size.x = 420.0
	_top_column.offset_left = -210.0
	_top_column.offset_right = 210.0
	_top_column.offset_top = 50.0
	_top_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Hud.add_child(_top_column)
	_make_notice_box()
	_make_traveller_box()


func _make_traveller_box() -> void:
	_traveller_box.visible = false
	var rows := VBoxContainer.new()
	_traveller_box.add_child(rows)
	_traveller_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_traveller_label.add_theme_font_size_override("font_size", 16)
	rows.add_child(_traveller_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(buttons)
	_accept_button.text = "Accept"
	_send_away_button.text = "Send away"
	for button: Button in [_accept_button, _send_away_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(140.0, 32.0)
		buttons.add_child(button)
	_accept_button.pressed.connect(func() -> void: _sim.accept_traveller())
	_send_away_button.pressed.connect(func() -> void: _sim.send_traveller_away())
	_top_column.add_child(_traveller_box)


func _refresh_traveller_box() -> void:
	var visit := _sim.visits.current
	_traveller_box.visible = visit != null
	if visit == null:
		return
	var memory := _sim.visits.get_memory(visit.definition, visit.person)
	# The greeting already says who it is.
	var lines := PackedStringArray([visit.definition.greet(visit.person, memory.visits) + "."])
	if memory.goodwill > 0:
		lines.append("Remembers you kindly: better prices")
	elif memory.goodwill < 0:
		lines.append("Remembers being sent away: worse prices")
	var offers := PackedStringArray()
	if visit.joins_as_worker:
		offers.append("joins as a worker")
	if not visit.gives.is_empty():
		offers.append(_describe_amounts(visit.gives))
	if visit.reveal_hex != FarmSim.NO_TARGET:
		offers.append("shows a hidden place %d hexes from the camp"
				% HexMath.distance(visit.reveal_hex, _sim.settlement_hex))
	if visit.cave_hex != FarmSim.NO_TARGET:
		offers.append("explores a cave %d hexes from the camp"
				% HexMath.distance(visit.cave_hex, _sim.settlement_hex))
	if visit.blessing > 0.0:
		var minutes := roundi(visit.blessing_seconds / 60.0)
		offers.append("a blessing: every worker %d%% faster for %d minutes"
				% [roundi(visit.blessing * 100.0), minutes])
	lines.append("Offers: " + ", ".join(offers))
	lines.append("Asks for: " + _describe_amounts(visit.wants))
	var seconds := ceili(visit.seconds_left)
	lines.append("Leaves in %d:%02d" % [seconds / 60, seconds % 60])
	_traveller_label.text = "\n".join(lines)
	_accept_button.disabled = not _sim.visits.can_accept(_sim)
	_accept_button.tooltip_text = "" if not _accept_button.disabled \
			else "Not enough in stock" if not visit.joins_as_worker \
			or _sim.worker_count < _sim.get_housing() else "No free room in a home"


func _make_notice_box() -> void:
	_notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_box.visible = false
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.add_theme_font_size_override("font_size", 17)
	_notice_box.add_child(_notice_label)
	_notice_timer.one_shot = true
	_notice_timer.timeout.connect(func() -> void: _notice_box.visible = false)
	add_child(_notice_timer)
	_top_column.add_child(_notice_box)


# A found landmark is news, shown at the top of the map for a while.
func _on_landmark_found(hex: Vector2i) -> void:
	var landmark := _sim.landmarks[hex]
	var named := _with_article(landmark.display_name.to_lower())
	if _notice_box.visible and not _found_names.is_empty():
		# A watchtower can show more landmarks at once; name them all, briefly.
		_found_names.append(named)
		var all_but_last := ", ".join(_found_names.slice(0, _found_names.size() - 1))
		_notice_label.text = "You found %s and %s! Point at them to see what they do." \
				% [all_but_last, _found_names[_found_names.size() - 1]]
	else:
		_found_names = [named]
		_notice_label.text = "You found %s! %s." % [named, landmark.description]
	_notice_box.visible = true
	_notice_timer.start(NOTICE_SECONDS)


static func _with_article(name: String) -> String:
	return ("an " if name.left(1) in ["a", "e", "i", "o", "u"] else "a ") + name


func _get_hint() -> String:
	match _placing:
		Placing.FARMSTEAD:
			return "Pick a green-edged hex. Fields inside the orange area will grow on their own."
		Placing.FARMLAND:
			return "Pick a green-edged hex. Trees there are cleared for good. Right-click cancels."
		Placing.LUMBER_CAMP:
			return "Pick a green-edged hex. Orange marks the trees its workers will chop. Right-click cancels."
		Placing.HUNTING_CABIN:
			return "Pick a green-edged hex. Orange marks the forests its hunters will hunt in. Right-click cancels."
		Placing.HUT:
			return "Pick a green-edged hex. Point at it to see what a hut would use there."
		Placing.CRAFT_BUILDING:
			return "Pick a green-edged hex in the village. Trees there are cleared."
		Placing.STOREHOUSE:
			return "Pick a green-edged hex in the village. Each storehouse lets the camp hold %d%% more of everything." % roundi((balance.storehouse_storage_growth - 1.0) * 100.0)
		Placing.BETTER_BUILDING:
			return "Pick a green-edged building to rebuild. Point at any building to see the cost."
	if _sim.farmsteads.is_empty():
		if _sim.can_afford_farmstead():
			return "Enough food for a farmstead. Build it near the field."
		return "An abandoned field lies near your camp (C). Click it to work the land."
	if _sim.worker_count == 0:
		return "The field grows on its own now, but you still harvest it. Save up for a worker."
	if not _sim.are_lumber_camps_unlocked:
		if _sim.idle_worker_count == _sim.worker_count:
			return "Your worker is idle. Click the farmstead (F), then + on the right."
		return "Your worker can explore the ancient ruins (?). Click them."
	if _sim.lumber_camps.is_empty():
		return "The ruins taught you to build lumber camps. Place one near a forest."
	var missing := _sim.get_missing_home_needs()
	if not missing.is_empty():
		return "Your homes lack %s. Workers are slower until there is enough." % ", ".join(
				missing.map(_get_ingredient_name))
	if _sim.idle_worker_count > 0:
		return "You have idle workers. Click a building and use + on the right to send them there."
	if _sim.huts.is_empty():
		return "The camp has little room. Save up for a hut to house more workers."
	if _sim.craft_buildings.is_empty():
		return "The village can learn crafts now. Build one from the panel on the right."
	if _sim.explored_caves.is_empty() and _sim.get_product_count(balance.mining_equipment) > 0:
		if _sim.get_unexplored_caves().is_empty():
			return "Mountains can hide caves. Build outward to reveal more of the land."
		return "With tools, someone could explore the caves in the mountains."
	if balance.discoveries.any(_sim.can_discover):
		return "You know enough to make a discovery. Open Discoveries on the left."
	if not _sim.get_improvable_hexes().is_empty():
		return "You can rebuild one of your buildings into something better."
	return "The land is yours. Click fields and bright trees to speed them up."


func _describe_hex(hex: Variant) -> String:
	if hex == null:
		return "Point at a hex to inspect it.\nMove: WASD or middle mouse\nZoom: mouse wheel\nBack to camp: H"
	if hex == _sim.settlement_hex:
		return "Your camp: room for %d workers" % balance.settlement_housing
	if _placing == Placing.BETTER_BUILDING and _sim.get_next_tier(hex) != null:
		return _describe_next_tier(hex)
	if _is_building(hex):
		return _describe_building_itself(hex) + "\nClick for details"
	if _sim.ruins.has(hex):
		return "Ancient ruins\n%s" % ("Click to explore" if _sim.can_explore_ruins()
				else "You need a worker to explore them")
	if _sim.is_ice(hex) and not _sim.landmarks.has(hex):
		return "Ice of the frozen lake: nothing can be built here, but carriers cross it " \
				+ "as fast as on road"
	if _sim.landmarks.has(hex):
		var landmark := _sim.landmarks[hex]
		var text := "%s\n%s" % [landmark.display_name, landmark.description]
		if _terrain.mountains.has(hex):
			text += "\n" + _describe_mountain(hex)
		return text
	if _terrain.mountains.has(hex):
		return _describe_mountain(hex)

	var lines := PackedStringArray()
	if _is_camp_or_site(hex):
		lines.append(_describe_camp(hex))
	if _is_cabin_or_site(hex):
		lines.append(_describe_cabin(hex))
	lines.append("%s, %s: %d food per harvest" % [_describe_climate(hex),
			SOIL_NAMES[_terrain.soil[hex]].to_lower(), _sim.get_food_per_harvest(hex)])
	match _terrain.ground.get(hex, TerrainMap.Ground.SOIL):
		TerrainMap.Ground.ROCK:
			lines.append("Rocky ground")
		TerrainMap.Ground.SAND:
			lines.append("Sandy ground")
	if _placing == Placing.HUT and _sim.can_place_in_village(hex):
		lines.append("A hut here uses " + _describe_needs(_sim.get_home_needs_at(hex, 0)))
	if _sim.forests.has(hex):
		lines.append("Forest: %d wood per chop" % _sim.get_wood_per_chop() if _sim.can_reach_forest(hex)
				else "Forest: needs a lumber camp nearby")
		lines.append("Game: %d of %d animals" % [floori(_sim.get_game(hex)), balance.game_per_forest])
		lines.append("Kept by the ancient grove: regrows fast, can't be cleared"
				if _sim.is_protected_forest(hex)
				else "Clearing it gives up to %d wood once" % balance.wood_from_clearing)
	if _sim.get_build_discount(hex) > 0.0 and _sim._is_free(hex):
		lines.append("Clay banks nearby: building here costs %d%% less"
				% roundi(_sim.get_build_discount(hex) * 100.0))
	if _sim.farmland.has(hex):
		lines.append("Right-click for details")
	if not _sim.has_farmstead_in_reach(hex) \
			and (_sim.farmland.has(hex) or _placing == Placing.FARMLAND):
		lines.append("No farmstead in reach: grows only when clicked")
	return "\n".join(lines)


func _is_building(hex: Vector2i) -> bool:
	return _sim.huts.has(hex) or _sim.storehouses.has(hex) or _sim.get_workplace(hex) != null


## Everything that stands on a hex and can be taken down again.
func _can_select(hex: Vector2i) -> bool:
	return _is_building(hex) or _sim.farmland.has(hex)


func _describe_upgrade(hex: Vector2i) -> String:
	if _sim.get_workplace(hex) == null:
		return ""
	var level := _sim.get_upgrade_level(hex)
	var plan := _sim.plan_upgrades(hex, _buy_amount_picker.get_amount())
	var count: int = maxi(plan.levels, 1)
	var cost: Dictionary = plan.cost if plan.levels > 0 else _sim.get_upgrade_cost(hex)
	return "Upgrade to level %d: workers here +%s%% faster (%s)\nNow: +%s%%" % [
			level + count, _format_percent(balance.upgrade_bonus_per_level * count),
			_describe_amounts(cost), _format_percent(_sim.get_upgrade_factor(hex) - 1.0)]


func _format_percent(share: float) -> String:
	return str(snappedf(share * 100.0, 0.1)).trim_suffix(".0")


func _describe_demolition(hex: Vector2i) -> String:
	match _sim.get_demolish_problem(hex):
		FarmSim.DemolishProblem.LAST_FIELD:
			return "Your last field has to stay"
		FarmSim.DemolishProblem.WORKERS_NEED_ROOM:
			return "Can't be taken down: its workers have nowhere else to live"
	var refund := _sim.get_refund(hex)
	if refund.is_empty():
		return "Take down, nothing comes back"
	return "Take down, returns " + _describe_amounts(refund)


## Whole amounts by ingredient, kept on one line with their names.
func _describe_amounts(amounts: Dictionary) -> String:
	var parts := PackedStringArray()
	for ingredient: Variant in amounts:
		parts.append("%s\u00a0%s" % [CostText.amount(amounts[ingredient]),
				_get_ingredient_name(ingredient).replace(" ", "\u00a0")])
	return ", ".join(parts)


func _describe_building(hex: Vector2i) -> String:
	var text := _describe_building_itself(hex)
	if _sim.get_outposts().has(hex):
		text += "\n" + _describe_carrier(hex)
	return text


func _describe_carrier(hex: Vector2i) -> String:
	if _sim.get_carried_per_minute(hex) <= 0.0:
		return "No way to the camp: goods pile up, then work stops"
	var place := _sim.get_workplace(hex)
	return "Carrier: %.1f s to the camp, up to %s/min\nWaiting: %d of %d" % [
			place.trip_seconds, CostText.amount(roundi(_sim.get_carried_per_minute(hex))),
			_sim.get_stored(hex), _sim.get_store_capacity()]


func _describe_building_itself(hex: Vector2i) -> String:
	if _sim.storehouses.has(hex):
		return "Storehouse: the camp holds %d%% more of everything" % roundi(
				(balance.storehouse_storage_growth - 1.0) * 100.0)
	if _sim.farmland.has(hex):
		return "Field on %s, %s land\n%d food per harvest, ripens in %.1f s" % [
				SOIL_NAMES[_terrain.soil[hex]].to_lower(), _describe_climate(hex).to_lower(),
				_sim.get_food_per_harvest(hex), _sim.get_field_grow_seconds(hex)]
	if _sim.huts.has(hex):
		return _describe_home(hex)
	if _sim.mines.has(hex):
		return _describe_mine(hex)
	if _sim.craft_buildings.has(hex):
		return _describe_craft_building(hex)
	var workers := _sim.get_workplace(hex).worker_count
	if _sim.farmsteads.has(hex):
		return "%s, fields in reach: %d\nWorkers: %d, %.1f food/min" % [
				_get_building_name(hex, "Farmstead"),
				_sim.get_fields_in_farmstead_reach(hex).size(), workers,
				_sim.get_output_per_minute(hex)]
	if _sim.hunting_cabins.has(hex):
		return "%s\nHunters: %d, %.1f food/min, at most %.1f/min for good" % [
				_describe_cabin(hex), workers, _sim.get_output_per_minute(hex),
				_sim.get_game_growth_per_second(hex) * 60.0 * balance.food_per_animal]
	return "%s\nWorkers: %d, %.1f wood/min" % [
			_describe_camp(hex), workers, _sim.get_output_per_minute(hex)]


func _describe_home(hex: Vector2i) -> String:
	var tier := _sim.get_current_tier(hex)
	var level := _sim.huts[hex]
	var text := "%s: room for %d workers\nUses %s\n%s, heating %d%%" % [
			"Hut" if tier == null else tier.display_name, _sim.get_home_housing(level),
			_describe_needs(_sim.get_home_needs_at(hex, level)), _describe_climate(hex),
			roundi(_sim.get_heating_factor(hex) * 100.0)]
	var share := _sim.get_home_share(level)
	if share < 0.995:
		text += "\nSupplied: %d%%" % floori(share * 100.0)
	return text


func _describe_climate(hex: Vector2i) -> String:
	match _sim.get_climate(hex):
		TerrainMap.Climate.FREEZING:
			return "Freezing"
		TerrainMap.Climate.COLD:
			return "Cold"
		TerrainMap.Climate.HOT:
			return "Hot"
		TerrainMap.Climate.SCORCHING:
			return "Scorching"
		_:
			return "Temperate"


## Amount and cap, like 4.5K/10.0K, kept on one line.
func _describe_stock(ingredient: Variant) -> String:
	return "%s/%s" % [CostText.amount(_sim.get_stock(ingredient)),
			CostText.amount(_sim.get_storage(ingredient))]


func _describe_settlement() -> String:
	var text := "Workers %d of %d, %d idle. Farmland %d" % [
			_sim.worker_count, _sim.get_housing(), _sim.idle_worker_count, _sim.farmland.size()]
	var needs := _sim.get_all_home_needs()
	if not needs.is_empty():
		text += "\nHomes use " + _describe_needs(needs)
	var speed := _sim.get_work_speed()
	if speed < 0.995:
		text += "\nWork speed: %d%%" % floori(speed * 100.0)
	if _sim.blessing_seconds_left > 0.0:
		var seconds := ceili(_sim.blessing_seconds_left)
		text += "\nBlessed: work %d%% faster, %d:%02d left" % [roundi(_sim.blessing * 100.0),
				seconds / 60, seconds % 60]
	return text


## Amounts stay on the same line as names.
func _describe_needs(needs: Dictionary) -> String:
	var parts := PackedStringArray()
	for ingredient: Variant in needs:
		var amount: float = needs[ingredient]
		parts.append("%s %s" % [
				CostText.amount(roundi(amount)) if amount >= 10.0 else str(snappedf(amount, 0.1)),
				_get_ingredient_name(ingredient)])
	return ", ".join(parts).replace(" ", "\u00a0").replace(",\u00a0", ", ") + " per minute"


func _get_ingredient_name(ingredient: Variant) -> String:
	if ingredient is MineralDefinition:
		return ingredient.display_name.to_lower()
	if ingredient is CraftBuildingDefinition:
		return ingredient.product_name.to_lower()
	return ingredient


func _describe_next_tier(hex: Vector2i) -> String:
	var tier := _sim.get_next_tier(hex)
	var products: Dictionary[CraftBuildingDefinition, int] = {}
	for product in tier.product_costs:
		products[product] = _sim.get_tier_product_cost(tier, product)
	var benefit := ""
	if tier is HomeDefinition:
		var level := _sim.huts[hex] + 1
		benefit = "Room for %d workers\nUses %s" % [
				_sim.get_home_housing(level), _describe_needs(_sim.get_home_needs_at(hex, level))]
	elif tier is WorkplaceTier:
		benefit = tier.description
	return "%s\n%s\n%s" % [tier.display_name, benefit, CostText.cost(
			_sim.get_tier_food_cost(tier), _sim.get_tier_wood_cost(tier), products)]


func _get_building_name(hex: Vector2i, plain_name: String) -> String:
	var tier := _sim.get_current_tier(hex)
	return plain_name if tier == null else tier.display_name


func _describe_craft_building(hex: Vector2i) -> String:
	var definition := _sim.craft_buildings[hex].definition
	var ingredients := PackedStringArray()
	if definition.food_per_product > 0:
		ingredients.append("%d food" % definition.food_per_product)
	if definition.wood_per_product > 0:
		ingredients.append("%d wood" % definition.wood_per_product)
	for mineral in definition.minerals_per_product:
		ingredients.append("%d %s" % [
				definition.minerals_per_product[mineral], mineral.display_name.to_lower()])
	var text := "%s: %s make %d %s\nWorkers: %d, up to %.1f/min" % [
			_get_building_name(hex, definition.display_name), ", ".join(ingredients),
			_sim.get_products_per_batch(hex), definition.product_name.to_lower(),
			_sim.craft_buildings[hex].worker_count, _sim.get_output_per_minute(hex)]
	var store := _sim.craft_buildings[hex].store
	if _sim.craft_buildings[hex].is_remote:
		text += "\nOut of town: its carrier takes %s to the camp and brings back what it lacks" \
				% definition.product_name.to_lower()
	if not store.is_empty():
		text += "\nHere: " + _describe_amounts(store)
	return text


func _describe_mine(hex: Vector2i) -> String:
	var mine := _sim.mines[hex]
	var title := "%s: %s" % [
			_get_building_name(hex, "Mine"), mine.mineral.display_name.to_lower()]
	if _sim.get_second_mineral_share(hex) > 0.0:
		title += " and some " + mine.second_mineral.display_name.to_lower()
	return "%s\nWorkers: %d, %.1f/min" % [
			title, mine.worker_count, _sim.get_output_per_minute(hex)]


func _describe_mountain(hex: Vector2i) -> String:
	if _sim.is_unexplored_cave(hex):
		return "Unknown cave\nClick to explore: " \
				+ CostText.cost(_sim.get_cave_cost(), 0, _sim.get_cave_materials())
	if not _sim.explored_caves.has(hex):
		return "Mountain: nothing can be built here"
	var mineral := _sim.explored_caves[hex]
	return "Cave with %s\nClick to build a mine: %s" % [mineral.display_name.to_lower(),
			CostText.cost(_sim.get_mine_cost(), _sim.get_mine_wood_cost(),
					_sim.get_mine_materials())]


## Everything that pays for research and better buildings, or goes into it.
func _describe_stocks() -> String:
	var parts := PackedStringArray()
	for mineral in balance.minerals:
		if _sim.is_mineral_discovered(mineral):
			parts.append("%s %s" % [mineral.display_name, _describe_stock(mineral)])
	for definition in balance.craft_buildings:
		# Knowledge comes from ruins too, before any library stands.
		if _sim.count_craft_buildings(definition) > 0 or _sim.get_product_count(definition) > 0:
			parts.append("%s %s" % [definition.product_name, _describe_stock(definition)])
	# Names and amounts stay on the same line.
	return ", ".join(parts).replace(" ", "\u00a0").replace(",\u00a0", ", ")


func _describe_cabin(hex: Vector2i) -> String:
	var grounds := _sim.get_hunting_grounds(hex)
	var animals := 0.0
	for forest in grounds:
		animals += _sim.get_game(forest)
	return "%s, forests in reach: %d, %d animals" % [
			_get_building_name(hex, "Hunter's cabin"), grounds.size(), floori(animals)]


func _describe_camp(hex: Vector2i) -> String:
	var reached := _sim.get_forests_in_camp_reach(hex)
	var shared := reached.filter(func(forest: Vector2i) -> bool:
		return _sim.lumber_camps.keys().any(func(camp: Vector2i) -> bool:
			return camp != hex and HexMath.distance(camp, forest) <= balance.camp_reach))
	var text := "%s, forests in reach: %d" % [
			_get_building_name(hex, "Lumber camp"), reached.size()]
	if not shared.is_empty():
		text += " (%d shared with other camps)" % shared.size()
	return text


## Puts the camp in the middle of the space between the panels.
func _center_on_settlement() -> void:
	var view_size := get_viewport_rect().size
	var left := _panel.custom_minimum_size.x if _panel.visible else 0.0
	var right := view_size.x - (_craft_panel.custom_minimum_size.x if _craft_panel.visible else 0.0)
	_camera.show_at(HexMath.to_pixel(_sim.settlement_hex, _board.hex_size),
			Vector2((left + right) * 0.5, view_size.y * 0.5))


func _on_hex_clicked(hex: Vector2i) -> void:
	if _try_place(hex):
		_set_placing(Placing.NOTHING)
	elif _placing != Placing.NOTHING:
		# Nothing is spent or selected by a click that just missed.
		_sim.work(hex)
	elif _is_building(hex):
		_select(hex)
		_sim.work(hex)
	elif not (_sim.explore_ruins(hex) or _sim.explore_cave(hex) or _sim.build_mine(hex)):
		_sim.work(hex)


func _on_hex_right_clicked(hex: Vector2i) -> void:
	if _placing != Placing.NOTHING:
		_set_placing(Placing.NOTHING)
	elif _can_select(hex):
		# Selects without working the field, so it can also be taken down.
		_select(hex)


func _try_place(hex: Vector2i) -> bool:
	match _placing:
		Placing.FARMSTEAD:
			return _sim.buy_farmstead_at(hex)
		Placing.FARMLAND:
			return _sim.buy_farmland_at(hex)
		Placing.LUMBER_CAMP:
			return _sim.buy_lumber_camp_at(hex)
		Placing.HUNTING_CABIN:
			return _sim.buy_cabin_at(hex)
		Placing.HUT:
			return _sim.buy_hut_at(hex)
		Placing.STOREHOUSE:
			return _sim.buy_storehouse_at(hex)
		Placing.CRAFT_BUILDING:
			return _sim.buy_craft_building_at(hex, _placing_definition)
		Placing.BETTER_BUILDING:
			return _sim.improve(hex)
		_:
			return false


func _on_research_bought(research: ResearchDefinition) -> void:
	_sim.buy_research_levels(research, _buy_amount_picker.get_amount())


func _on_hover_changed(hex: Variant) -> void:
	_hovered_hex = hex
	_refresh_hover()
