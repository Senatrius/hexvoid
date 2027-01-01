extends Node
## Playable test of a young settlement. Connects a [World] to the map and the
## panels: passes on what the player does and shows the result. No game rules live
## here, and what each panel says is up to the panel.

const SAVE_PATH := "user://settlement.json"
## Shorter absences are made up for without a message.
const MIN_AWAY_MESSAGE_SECONDS := 60.0
## The panels show the state a few times a second. Refreshing after every single
## change would redraw them far more often late in the game.
const REFRESH_SECONDS := 0.2

## Number of hexes on a new map.

var _catalog: Catalog
var _world: World
var _settlement: Settlement
var _text: HexText
var _hovered_hex: Variant = null # Vector2i, or null.
var _selected_hex: Variant = null # Vector2i of a building or field, or null.
# The building or tile being placed, or null.
var _placing: DataDef
var _is_rebuilding := false
# Where the selected building sends its goods.
var _is_picking_target := false
# When the simulation last ran, to notice gaps such as a sleeping computer.
var _last_tick_at := 0.0
var _known_hex_count := 0
var _map_seed := 0
var _refresh_timer := Timer.new()
var _discovery_screen := DiscoveryScreen.new()
var _overview_screen := OverviewScreen.new()
var _world_screen := WorldScreen.new()
var _notice_box := NoticeBox.new()
var _traveller_badge := TravellerBadge.new()
var _sky_view := SkyView.new()
var _needs_list := NeedsList.new()
var _test_speed := TestSpeed.new()
# To whatever is on screen now.
var _connections := Connections.new()
var _craft_sections: Dictionary[BuildingDef, CraftSection] = {}

@onready var _map_view: MapView = %MapView
@onready var _world_map_view: WorldMapView = %WorldMapView
@onready var _panel_fold_button: Button = %PanelFoldButton
@onready var _craft_fold_button: Button = %CraftFoldButton
@onready var _panel: PanelContainer = %Panel
@onready var _craft_panel: PanelContainer = %CraftPanel
@onready var _on_the_way_label: Label = %OnTheWayLabel
@onready var _stocks_label: Label = %StocksLabel
@onready var _side_tabs: TabContainer = %SideTabs
@onready var _craft_tab: Control = %Crafts
@onready var _research_tab: Control = %Research
@onready var _levels_tab: Control = %Levels
@onready var _workers_tab: Control = %Workers
@onready var _workers_section: WorkersSection = %WorkersSection
@onready var _building_tab: Control = %Building
@onready var _discoveries_button: Button = %DiscoveriesButton
@onready var _overview_button: Button = %OverviewButton
@onready var _world_button: Button = %WorldButton
@onready var _settlement_picker: SettlementPicker = %SettlementPicker
@onready var _research_overview: ResearchOverview = %ResearchOverview
@onready var _levels_section: LevelsSection = %LevelsSection
@onready var _buy_amount_picker: BuyAmountPicker = %BuyAmountPicker
@onready var _building_section: BuildingSection = %BuildingSection
@onready var _craft_rows: VBoxContainer = %CraftRows
@onready var _hint_label: Label = %HintLabel
@onready var _food_label: Label = %FoodLabel
@onready var _wood_label: Label = %WoodLabel
@onready var _counts_label: Label = %CountsLabel
@onready var _build_list: BuildList = %BuildList
@onready var _worker_button: Button = %WorkerButton
@onready var _improve_button: Button = %ImproveButton
@onready var _hover_label: Label = %HoverLabel
@onready var _autosave_timer: Timer = %AutosaveTimer
@onready var _away_dialog: AcceptDialog = %AwayDialog
@onready var _restart_button: Button = %RestartButton
@onready var _new_map_button: Button = %NewMapButton


func _ready() -> void:
	_catalog = Catalog.load_all()
	_connect_map()
	_connect_left_panel()
	_connect_right_panel()
	_make_top_column()
	_test_speed.break_taken.connect(func(hours: float) -> void: _catch_up(hours * 3600.0))
	$Hud.add_child(_test_speed)
	# Last in the HUD, so it covers the map and both panels.
	_discovery_screen.setup(_catalog.discoveries.values())
	_discovery_screen.closed.connect(_set_map_controls.bind(true))
	_discovery_screen.chosen.connect(func(discovery: DiscoveryDef) -> void:
		_after(_world.discoveries.make(discovery, _settlement.storage)))
	$Hud.add_child(_discovery_screen)
	_overview_screen.closed.connect(_set_map_controls.bind(true))
	$Hud.add_child(_overview_screen)
	_connect_world_map()
	_autosave_timer.timeout.connect(_save)
	_refresh_timer.wait_time = REFRESH_SECONDS
	_refresh_timer.timeout.connect(_refresh)
	add_child(_refresh_timer)
	if not _load():
		_start_new_map()
	_refresh_timer.start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save()


func _physics_process(delta: float) -> void:
	var now := Time.get_unix_time_from_system()
	if now - _last_tick_at > MIN_AWAY_MESSAGE_SECONDS:
		_catch_up(now - _last_tick_at)
	_last_tick_at = now
	_test_speed.tick(_world, delta)


func _unhandled_input(event: InputEvent) -> void:
	# Right-clicks on the land arrive through the map; this one is beside it.
	var is_right_click: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT
	if _world_screen.visible:
		return
	if event.is_action_pressed(&"camera_home"):
		_center_on_settlement()
		get_viewport().set_input_as_handled()
	elif _is_choosing() and (is_right_click or event.is_action_pressed(&"ui_cancel")):
		_stop_choosing()
		get_viewport().set_input_as_handled()


# --- Setting up ---

func _connect_map() -> void:
	_map_view.hex_clicked.connect(_on_hex_clicked)
	_map_view.hex_right_clicked.connect(_on_hex_right_clicked)
	_map_view.hover_changed.connect(_on_hover_changed)
	for panel: Control in [_panel, _craft_panel]:
		panel.mouse_entered.connect(_map_view.clear_hover)
	get_viewport().size_changed.connect(_refresh_panels)
	for button: Button in [_panel_fold_button, _craft_fold_button]:
		button.toggled.connect(func(_is_folded: bool) -> void: _refresh_panels())


func _connect_megaprojects() -> void:
	_world_screen.megaproject_started.connect(
			func(definition: MegaprojectDef, region: WorldRegion) -> void:
				if definition.kind == MegaprojectDef.Kind.ROAD:
					_after(_world.megaprojects.start_road(
							definition, _settlement.region, region.hex, _world))
				else:
					_after(_world.megaprojects.start(definition, region.hex, _world)))
	_world_screen.megaproject_picked.connect(func(site: MegaprojectSite) -> void:
		_world.megaprojects.work_on(site)
		_refresh())
	_world_screen.supply_wagon_added.connect(func() -> void:
		_after(_world.megaprojects.add_wagon(_get_supply_line())))
	_world_screen.supply_wagon_removed.connect(func() -> void:
		_after(_world.megaprojects.remove_wagon(_get_supply_line())))
	_world_screen.supply_share_picked.connect(func(share: float) -> void:
		_get_supply_line().kept_share = share)
	_world_screen.road_trade_switched.connect(func(is_on: bool) -> void:
		_world.road_trade.is_on = is_on)


func _get_supply_line() -> SupplyLine:
	return _world.megaprojects.get_line(_settlement.region)


func _connect_world_map() -> void:
	_world_map_view.setup(_map_view)
	_world_screen.setup(_world_map_view)
	_world_screen.closed.connect(_leave_world_map)
	_world_screen.scouts_sent.connect(func(region: WorldRegion) -> void:
		_after(_world.scouting.send(region, _settlement)))
	_world_screen.expedition_sent.connect(func(plan: ExpeditionPlan, region: WorldRegion) -> void:
		if _world.expeditions.send(plan, region, _world):
			_world_screen.clear_plan()
			_refresh())
	_world_screen.settlement_picked.connect(_look_at)
	_world_screen.explorers_sent.connect(func(count: int, region: WorldRegion) -> void:
		_after(_world.explorers.send(count, region.hex, _settlement)))
	_world_screen.explorers_redirected.connect(func(region: WorldRegion) -> void:
		_after(_world.explorers.go_to(region.hex)))
	_world_screen.explorers_called_home.connect(func() -> void:
		_world.explorers.go_home()
		_refresh())
	_world_screen.attack_ordered.connect(func(party: Party) -> void: party.attack())
	_world_screen.retreat_ordered.connect(func(party: Party) -> void:
		party.go_home()
		_refresh())
	_world_screen.delvers_sent.connect(func(people: int, region: WorldRegion) -> void:
		_after(_world.delves.send(people, region, _world)))
	_world_screen.delvers_called_home.connect(func() -> void:
		_world.delves.go_home()
		_refresh())
	_world_screen.delve_camp_ordered.connect(func(region: WorldRegion) -> void:
		_after(_world.delves.build_camp(region, _world)))
	_world_screen.delve_hold_switched.connect(func(holds: bool) -> void:
		_world.delves.holds = holds)
	_world_screen.outpost_built.connect(func(region: WorldRegion) -> void:
		_after(_world.outposts.build(region, _world)))
	_world_screen.outpost_improved.connect(func(outpost: Outpost) -> void:
		_after(_world.outposts.improve(outpost, _settlement.storage)))
	_world_screen.outpost_redirected.connect(func(outpost: Outpost) -> void:
		_after(_world.outposts.redirect(outpost, _settlement.region)))
	_connect_megaprojects()
	_world_screen.wagon_built.connect(func() -> void:
		_after(_world.wagons.build(_settlement.storage)))
	_world_screen.route_opened.connect(
			func(from: Vector2i, to: Vector2i, resource: ResourceDef) -> void:
				_after(_world.trade.open(from, to, resource)))
	_world_screen.route_closed.connect(func(route: TradeRoute) -> void:
		_world.trade.close(route, _world)
		_refresh())
	_settlement_picker.picked.connect(_look_at)
	add_child(_world_screen)
	_world_button.pressed.connect(_open_world_map)


func _connect_left_panel() -> void:
	_build_list.setup(_catalog)
	_build_list.picked.connect(_toggle_placing)
	_improve_button.pressed.connect(_toggle_rebuilding)
	_worker_button.pressed.connect(func() -> void: _after(_settlement.workforce.hire()))
	_restart_button.pressed.connect(func() -> void: _start_map(_map_seed))
	_new_map_button.pressed.connect(_start_new_map)


func _connect_right_panel() -> void:
	for definition: BuildingDef in _catalog.buildings.values():
		if definition.production != null and definition.tier <= 1:
			_add_craft_section(definition)
	_research_overview.setup(_catalog, _on_research_bought)
	_discoveries_button.pressed.connect(_open_discoveries)
	_overview_button.pressed.connect(_open_overview)
	_buy_amount_picker.changed.connect(_refresh)
	_levels_section.all_bought.connect(func() -> void:
		_after(_settlement.upgrades.buy_all(
				_settlement.buildings.get_all(), _buy_amount_picker.get_amount()) > 0))
	_levels_section.group_bought.connect(_on_group_bought)
	_levels_section.growth_bought.connect(_buy_levels)
	_connect_workers()
	_side_tabs.tab_changed.connect(func(_tab: int) -> void: _refresh.call_deferred())
	_narrow_tabs()
	_building_section.setup(_catalog.research.values(), _on_research_bought)
	_building_section.worker_added.connect(func() -> void:
		_after(_settlement.workforce.assign(_get_selected())))
	_building_section.worker_removed.connect(func() -> void:
		_after(_settlement.workforce.unassign(_get_selected())))
	_building_section.improve_pressed.connect(func() -> void:
		_after(_settlement.construction.rebuild(_selected_hex)))
	_building_section.upgrade_pressed.connect(func() -> void:
		_buy_levels(_get_selected()))
	_building_section.demolish_confirmed.connect(func() -> void:
		_after(_settlement.construction.demolish(_selected_hex)))
	_building_section.work_list_changed.connect(func(recipes: Array[RecipeDef]) -> void:
		_after(_settlement.production.set_work_list(_get_selected(), recipes)))
	_building_section.kept_changed.connect(func(resource: ResourceDef, share: float) -> void:
		_after(_settlement.reserves.set_share(resource, share)))
	_building_section.route_pressed.connect(_on_route_pressed)
	_building_section.target_pressed.connect(_toggle_picking_target)
	_building_section.offer_accepted.connect(func(visit: Visit) -> void:
		_after(_world.visits.accept(visit, _world)))
	_building_section.traveller_sent_away.connect(func(visit: Visit) -> void:
		_world.visits.send_away(visit)
		_refresh())
	_building_section.treasure_picked.connect(func(treasure: TreasureDef) -> void:
		if treasure == null:
			_world.treasures.take_out(_settlement.region, _selected_hex, _world)
		else:
			_world.treasures.put(treasure, _settlement, _selected_hex, _world)
		_refresh())
	_building_section.calling_picked.connect(func(calling: CallingDef) -> void:
		_after(_world.callings.take_up(calling, _settlement)))
	_building_section.project_delivered.connect(func(share: float) -> void:
		var site := _world.projects.get_at(_settlement.region, _selected_hex)
		_after(site != null
				and _world.projects.deliver_from(_settlement.storage, site, share)))
	_building_section.project_given_up.connect(func() -> void:
		_world.projects.abandon(_settlement.storage)
		_refresh())
	_needs_list.place_picked.connect(_go_to)
	_needs_list.work_given.connect(func() -> void:
		_after(_needs_list.give_work() > 0)
		_needs_list.refresh())
	_needs_list.move_pressed.connect(func() -> void:
		_after(_needs_list.move_people() > 0)
		_needs_list.refresh())
	$Hud.add_child(_needs_list)
	_traveller_badge.pressed.connect(_go_to_market)
	$Hud.add_child(_traveller_badge)
	_sky_view.star_clicked.connect(func() -> void: _after(_world.sky.catch_star(_world)))
	$Hud.add_child(_sky_view)
	# Behind the panels.
	$Hud.move_child(_sky_view, 0)


func _add_craft_section(definition: BuildingDef) -> void:
	var section := CraftSection.new()
	section.setup(definition)
	section.worker_added.connect(func() -> void:
		_after(_settlement.workforce.assign_to_kind(definition)))
	section.worker_removed.connect(func() -> void:
		_after(_settlement.workforce.unassign_from_kind(definition)))
	section.build_pressed.connect(_toggle_placing.bind(definition))
	_craft_rows.add_child(section)
	_craft_sections[definition] = section


# News, at the top of the map under the Discoveries button.
func _make_top_column() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER_TOP)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.custom_minimum_size.x = 420.0
	column.offset_left = -210.0
	column.offset_right = 210.0
	column.offset_top = 50.0
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_notice_box)
	$Hud.add_child(column)


# Tabs with counts only fit with less padding than the default theme's.
func _connect_workers() -> void:
	_workers_section.worker_added.connect(func(group: StringName) -> void:
		_after(_settlement.workforce.assign_to_any(
				_settlement.work_orders.get_groups()[group])))
	_workers_section.worker_removed.connect(func(group: StringName) -> void:
		_after(_settlement.workforce.unassign_from_any(
				_settlement.work_orders.get_groups()[group])))
	_workers_section.managed.connect(func(group: StringName, is_on: bool) -> void:
		_settlement.work_orders.set_group_managed(group, is_on)
		_refresh())
	_workers_section.everything_managed.connect(func(is_on: bool) -> void:
		_settlement.work_orders.set_everything_managed(is_on)
		_refresh())
	_workers_section.free_changed.connect(func(difference: int) -> void:
		_settlement.work_orders.free_count += difference
		_refresh())


func _narrow_tabs() -> void:
	for style_name: StringName in [&"tab_selected", &"tab_unselected", &"tab_hovered",
			&"tab_disabled"]:
		var style := _side_tabs.get_theme_stylebox(style_name).duplicate()
		style.content_margin_left = 3.0
		style.content_margin_right = 3.0
		_side_tabs.add_theme_stylebox_override(style_name, style)


# --- Maps and saves ---

func _start_new_map() -> void:
	_start_map(randi())


## The same seed always gives the same map.
func _start_map(map_seed: int) -> void:
	_map_seed = map_seed
	var terrain := TerrainMap.generate(HexMath.nearest_hexes(Vector2i.ZERO,
			_catalog.rules.exploration.home_size), map_seed,
			_catalog.rules.exploration.home_climates)
	_show_world(World.start_new(
			terrain, StartingLayout.generate(terrain, map_seed, _catalog), _catalog, map_seed))
	_save()


func _show_world(world: World) -> void:
	_world = world
	_last_tick_at = Time.get_unix_time_from_system()
	world.scouting.returned.connect(func(_region: WorldRegion, count: int) -> void:
		_notice_box.show_text(
				"Your scouts are back. They know %d more regions now. Open the world to see them."
				% count))
	world.expeditions.arrived.connect(_on_expedition_arrived)
	world.explorers.found.connect(func(place: PlaceDef) -> void:
		_notice_box.show_text("Your explorers found something: %s!"
				% place.display_name.to_lower()))
	world.explorers.returned.connect(_on_explorers_returned)
	world.explorers.waiting_began.connect(func(region: WorldRegion) -> void:
		_notice_box.show_text("Your explorers stand before %s who guard something. They wait "
				% region.guard.display_name.to_lower() + "for you. Open the world."))
	world.explorers.fight_ended.connect(_on_fight_ended)
	world.delves.returned.connect(_on_delvers_returned)
	world.delves.waiting_began.connect(func(guardian: GuardDef) -> void:
		_notice_box.show_text("Your people stand before %s. It will be close, so they wait "
				% guardian.display_name.to_lower() + "for you. Open the world."))
	world.megaprojects.finished.connect(_on_megaproject_finished)
	_world_screen.show_world(world)
	_world_screen.clear_plan()
	_sky_view.show_world(world)
	_look_at(world.current)


func _on_megaproject_finished(definition: MegaprojectDef) -> void:
	_notice_box.show_text("The %s is finished! %s."
			% [definition.display_name, definition.description])


## Shows another settlement. The others go on working.
func _look_at(settlement: Settlement) -> void:
	_world.current = settlement
	_settlement = settlement
	_text = HexText.new(_world)
	_connections.clear()
	_connections.add(settlement.landmark_found, _notice_box.show_landmark)
	_known_hex_count = 0
	_selected_hex = null
	_needs_list.show_world(_world, _catalog.rules.workers)
	_notice_box.hide()
	_world_screen.close()
	_map_view.show_world(_world)
	_stop_choosing()
	# The window has its final size only after the first frame.
	_center_on_settlement.call_deferred()


func _on_fight_ended(_region: WorldRegion, is_won: bool) -> void:
	# What they found there says enough after a win.
	if not is_won:
		_notice_box.show_text("Your explorers lost a fight. They are hurt and on their way "
				+ "home, but the guards are weaker now.")


func _on_explorers_returned(finds: Explorers.Finds) -> void:
	var lines := PackedStringArray(["Your explorers are back."])
	for relic in finds.relics:
		lines.append("They brought a relic! %s: %s." % [relic.display_name, relic.description])
	if not finds.goods.is_empty():
		lines.append("They brought %s." % CostText.cost(finds.goods))
	_notice_box.show_text("\n".join(lines))


func _on_delvers_returned(finds: Delves.Finds) -> void:
	var lines := PackedStringArray(["Your people are back from below."])
	for treasure in finds.treasures:
		lines.append("They found: %s. %s." % [treasure.display_name,
				treasure.describe(_world.treasures.get_level(treasure))])
	if not finds.treasures.is_empty():
		lines.append("Click a building to put a treasure in.")
	_notice_box.show_text("\n".join(lines))


func _on_expedition_arrived(settlement: Settlement, is_new: bool) -> void:
	var place := _world.get_settlement_name(settlement)
	_notice_box.show_text(("Your settlers have reached %s. Open the world to go there."
			if is_new else "Your wagons have reached %s.") % place)


func _save() -> void:
	SaveFile.write(SAVE_PATH, {
		"saved_at": Time.get_unix_time_from_system(),
		"map_seed": _map_seed,
		"world": _world.to_save_data(),
	})


func _load() -> bool:
	var data := SaveFile.read(SAVE_PATH)
	if data.is_empty():
		return false
	if not data.has_all(["saved_at", "map_seed", "world"]):
		SaveFile.set_aside(SAVE_PATH)
		return false
	_map_seed = data.map_seed
	_show_world(World.from_save_data(data.world, _catalog))
	_catch_up(Time.get_unix_time_from_system() - data.saved_at)
	return true


## Gives the settlement the time it missed and says what came of it.
func _catch_up(seconds_away: float) -> void:
	# The clock can also have been set back, which must not undo anything.
	var seconds := clampf(seconds_away, 0.0, _catalog.rules.max_offline_hours * 3600.0)
	var before := _settlement.storage.resources.duplicate()
	_world.pass_time(seconds)
	_refresh()
	if seconds >= MIN_AWAY_MESSAGE_SECONDS:
		_away_dialog.dialog_text = _describe_absence(seconds, before)
		_away_dialog.popup_centered()


func _describe_absence(seconds: float, before: Dictionary[StringName, float]) -> String:
	var minutes := floori(seconds / 60.0)
	var lines := PackedStringArray(["%s worked for %d h %d min while you were away." % [
			_world.get_settlement_name(_settlement), floori(minutes / 60.0), minutes % 60]])
	for resource: ResourceDef in _catalog.resources.values():
		var change := roundi(_settlement.storage.get_amount(resource.id)
				- before.get(resource.id, 0.0))
		if change != 0:
			lines.append("%s: %+d" % [resource.display_name, change])
	if lines.size() == 1:
		lines.append("Nothing was produced. Assign workers to change that.")
	return "\n".join(lines)


# --- What the player does ---

func _on_hex_clicked(hex: Vector2i) -> void:
	if _world.sky.collect(hex, _world):
		_refresh()
		return
	if _is_choosing():
		if _try_chosen(hex):
			_stop_choosing()
		else:
			# Nothing is spent or selected by a click that just missed.
			_work(hex)
		return
	if _world.projects.get_at(_settlement.region, hex) != null:
		_select(hex)
		return
	if _settlement.buildings.get_at(hex) != null:
		_select(hex)
		_work(hex)
		return
	var did_something := _settlement.exploration.explore_ruins(
			hex, _settlement.workforce, _settlement.storage) \
			or _settlement.exploration.explore_cave(hex, _settlement.storage) \
			or _settlement.construction.build(_catalog.get_mine(), hex)
	if not did_something:
		_work(hex)
	_refresh()


func _on_hex_right_clicked(hex: Vector2i) -> void:
	if _is_choosing():
		_stop_choosing()
	elif _can_select(hex):
		# Selects without working the field, so it can also be taken down.
		_select(hex)


func _work(hex: Vector2i) -> void:
	if _settlement.click(hex):
		_map_view.flash_click(hex)
		_refresh()


func _try_chosen(hex: Vector2i) -> bool:
	if _is_rebuilding:
		return _settlement.construction.rebuild(hex)
	if _is_picking_target:
		return _settlement.ways.choose_target(_selected_hex, hex)
	if _placing is ProjectDef:
		return _world.projects.start(_placing, hex, _settlement)
	if _placing is TileDef:
		return _settlement.construction.plant(_placing, hex)
	return _settlement.construction.build(_placing, hex)


func _toggle_placing(def: DataDef) -> void:
	_placing = null if _placing == def else def
	_is_rebuilding = false
	_is_picking_target = false
	_refresh()


func _toggle_rebuilding() -> void:
	_placing = null
	_is_picking_target = false
	_is_rebuilding = not _is_rebuilding
	_refresh()


func _toggle_picking_target() -> void:
	_placing = null
	_is_rebuilding = false
	_is_picking_target = not _is_picking_target
	_refresh()


func _is_choosing() -> bool:
	return _placing != null or _is_rebuilding or _is_picking_target


func _stop_choosing() -> void:
	_placing = null
	_is_rebuilding = false
	_is_picking_target = false
	_refresh()


func _buy_levels(building: BuildingInstance) -> void:
	_after(_settlement.upgrades.buy(building, _buy_amount_picker.get_amount()) > 0)


func _on_group_bought(resource: ResourceDef) -> void:
	for group in _settlement.upgrades.get_groups(_settlement.buildings.get_all()):
		if group.resource == resource:
			_after(_settlement.upgrades.buy_group(group, _buy_amount_picker.get_amount()) > 0)


func _on_research_bought(research: ResearchDef) -> void:
	_after(_world.research.buy(
			research, _buy_amount_picker.get_amount(), _settlement.storage) > 0)


func _on_route_pressed() -> void:
	var building := _get_selected()
	if building.definition.production != null:
		for supplier in _settlement.ways.get_possible_suppliers(building):
			_settlement.ways.set_sends_to_production(supplier.position, true)
	else:
		_settlement.ways.set_sends_to_production(building.position,
				not _settlement.ways.sends_to_production(building.position))
	_refresh()


# Shows a change at once instead of with the next refresh.
func _after(did_change: bool) -> void:
	if did_change:
		_refresh()


func _open_discoveries() -> void:
	_stop_choosing()
	_map_view.clear_hover()
	_set_map_controls(false)
	_discovery_screen.open(_world)


func _open_overview() -> void:
	_stop_choosing()
	_map_view.clear_hover()
	_set_map_controls(false)
	_overview_screen.open(_world)


# The settlement goes on, but the map of the world takes the whole screen.
func _open_world_map() -> void:
	_stop_choosing()
	_map_view.set_shown(false)
	$Hud.visible = false
	_world_screen.open(_world)


func _leave_world_map() -> void:
	$Hud.visible = true
	_map_view.set_shown(true)


# The map stays still behind the discovery screen.
func _set_map_controls(is_on: bool) -> void:
	_map_view.set_controls(is_on)


# --- Selecting ---

func _get_selected() -> BuildingInstance:
	return null if _selected_hex == null else _settlement.buildings.get_at(_selected_hex)


## Everything that stands on a hex and can be taken down again.
func _can_select(hex: Vector2i) -> bool:
	return _settlement.buildings.get_at(hex) != null \
			or _settlement.land.get_planted(hex) != null \
			or _world.projects.get_at(_settlement.region, hex) != null


func _select(hex: Vector2i) -> void:
	_selected_hex = hex
	_craft_fold_button.button_pressed = false
	_refresh()
	_side_tabs.current_tab = _side_tabs.get_tab_idx_from_control(_building_tab)


# --- Showing ---

func _refresh() -> void:
	if _world == null:
		return
	if _selected_hex != null and not _can_select(_selected_hex):
		_selected_hex = null
		_is_picking_target = false
	_refresh_left_panel()
	_refresh_right_panel()
	_refresh_panels()
	_traveller_badge.refresh(_world)
	_discovery_screen.refresh(_world)
	_world_screen.refresh(_world)
	if _settlement.map.revealed.size() != _known_hex_count:
		_known_hex_count = _settlement.map.revealed.size()
		_map_view.camera.bounds = _map_view.get_revealed_rect()
	_map_view.placeable_hexes = _get_placeable_hexes()
	_map_view.selected_hex = _selected_hex
	_refresh_hover()


func _refresh_left_panel() -> void:
	var workforce := _settlement.workforce
	_food_label.text = _describe_stock(_catalog.rules.travellers.currency)
	_wood_label.text = _describe_stock(_catalog.rules.travellers.guide_wants)
	_wood_label.visible = _is_seen(_catalog.rules.travellers.guide_wants)
	_counts_label.text = _describe_settlement()
	_counts_label.visible = workforce.is_hiring()
	_hint_label.text = Hints.REBUILDING if _is_rebuilding \
			else Hints.PICKING_TARGET if _is_picking_target \
			else Hints.get_hint(_world, _placing)
	_build_list.refresh(_world, _placing)
	_worker_button.visible = workforce.is_hiring()
	_worker_button.text = "Worker (%s)" % (
			CostText.cost(workforce.get_cost()) if workforce.has_room() else "no room")
	_worker_button.disabled = not workforce.can_hire()
	_improve_button.visible = _settlement.buildings.get_all().any(
			func(building: BuildingInstance) -> bool:
				return _settlement.construction.get_next_tier(building.position) != null)
	_improve_button.text = "Cancel" if _is_rebuilding else "Improve a building"
	_improve_button.disabled = not _is_rebuilding \
			and _settlement.construction.get_rebuildable_hexes().is_empty()


func _refresh_right_panel() -> void:
	# Always there and always one line, or it would move the buttons below it just as
	# someone clicks.
	var on_the_way := _settlement.carriers.get_goods_on_the_way()
	_on_the_way_label.text = "On the way: " + (
			"nothing" if on_the_way.is_empty() else CostText.cost(on_the_way))
	_on_the_way_label.tooltip_text = _on_the_way_label.text
	_stocks_label.text = _describe_stocks()
	_stocks_label.visible = not _stocks_label.text.is_empty()
	for definition in _craft_sections:
		_craft_sections[definition].refresh(_settlement, _placing == definition)

	var amount := _buy_amount_picker.get_amount()
	var known := _catalog.research.values().filter(func(research: ResearchDef) -> bool:
		return _world.research.is_known(research, _settlement.storage))
	var affordable := known.filter(func(research: ResearchDef) -> bool:
		return _world.research.plan(
				research, BuyAmount.levels(1), _settlement.storage).levels > 0).size()
	_set_tab(_craft_tab, "Crafts", _craft_sections.values().any(
			func(section: CraftSection) -> bool: return section.visible))
	_set_tab(_research_tab, "Research" if affordable == 0 else "Research %d" % affordable,
			not known.is_empty())
	var groups := _settlement.upgrades.get_groups(_settlement.buildings.get_all())
	_set_tab(_levels_tab, "Levels",
			not groups.is_empty() or not _settlement.upgrades.get_growing().is_empty())
	_set_tab(_workers_tab, "Workers", _settlement.workforce.is_hiring())
	_set_tab(_building_tab, "Building", _selected_hex != null)
	# Only matters where something has levels.
	_buy_amount_picker.visible = not known.is_empty() or not groups.is_empty()
	# Working out a whole settlement takes a moment, so only for someone to see.
	if _levels_tab.is_visible_in_tree():
		_levels_section.refresh(_settlement, _text, groups, amount)
	if _workers_tab.is_visible_in_tree():
		_workers_section.refresh(_world)
	_research_overview.refresh(_world, amount)
	if _selected_hex != null:
		_building_section.refresh(_world, _text, _selected_hex, amount)

	var discoverable := _catalog.discoveries.values().filter(
			func(discovery: DiscoveryDef) -> bool:
				return _world.discoveries.can_make(discovery, _settlement.storage)).size()
	_discoveries_button.visible = _is_seen(_catalog.rules.travellers.knowledge)
	_discoveries_button.text = "Discoveries" if discoverable == 0 \
			else "Discoveries (%d ready)" % discoverable
	_overview_button.visible = _world.work_manager.is_known(_world)
	_world_button.visible = _world.scouting.is_map_known()
	var is_waiting := _world.explorers.is_waiting or _world.delves.is_waiting
	_world_button.text = "World (!)" if is_waiting else "World"
	_settlement_picker.refresh(_world)


func _set_tab(tab: Control, title: String, is_available: bool) -> void:
	var index := _side_tabs.get_tab_idx_from_control(tab)
	_side_tabs.set_tab_title(index, title)
	_side_tabs.set_tab_hidden(index, not is_available)
	# With every tab hidden none is chosen, and the panel would stay empty.
	if is_available and _side_tabs.current_tab == -1:
		_side_tabs.current_tab = index


## Each fold button sits beside its panel, or in the corner once it is folded.
## The folded left one still shows what there is to spend.
func _refresh_panels() -> void:
	if _world == null:
		return
	var view_size := get_viewport().get_visible_rect().size
	var is_folded := _panel_fold_button.button_pressed
	_panel.visible = not is_folded
	var stocks := _food_label.text
	if _wood_label.visible:
		stocks += "   " + _wood_label.text
	_panel_fold_button.text = stocks + "   >" if is_folded else "<"
	_panel_fold_button.reset_size()
	_panel_fold_button.position.x = 0.0 if is_folded else _panel.custom_minimum_size.x

	var are_crafts_folded := _craft_fold_button.button_pressed
	var has_crafts := _side_tabs.current_tab != -1
	_craft_panel.visible = has_crafts and not are_crafts_folded
	_craft_fold_button.visible = has_crafts
	_craft_fold_button.text = "<   More" if are_crafts_folded else ">"
	_craft_fold_button.reset_size()
	_craft_fold_button.position.x = view_size.x - _craft_fold_button.size.x \
			- (0.0 if are_crafts_folded else _craft_panel.custom_minimum_size.x)
	var left := _panel.custom_minimum_size.x if _panel.visible else 0.0
	var right := view_size.x - (
			_craft_panel.custom_minimum_size.x if _craft_panel.visible else 0.0)
	_needs_list.position = Vector2(left + 12.0, 48.0)
	_traveller_badge.place(Vector2(right, view_size.y))
	_sky_view.set_free_area(Rect2(left, 0.0, right - left, view_size.y))


func _get_placeable_hexes() -> Array[Vector2i]:
	if _is_rebuilding:
		return _settlement.construction.get_rebuildable_hexes()
	if _is_picking_target:
		return _settlement.ways.get_possible_targets(_selected_hex)
	if _placing is ProjectDef:
		return _world.projects.get_places(_placing, _settlement)
	if _placing is TileDef:
		return _settlement.construction.sites.get_planting_sites(_placing)
	if _placing is BuildingDef:
		return _settlement.construction.sites.get_sites(_placing)
	return []


func _on_hover_changed(hex: Variant) -> void:
	_hovered_hex = hex
	_refresh_hover()


func _refresh_hover() -> void:
	_map_view.reached_hexes = _get_reached_hexes()
	if _hovered_hex == null:
		_hover_label.text = "Point at a hex to inspect it.\nMove: WASD or middle mouse\n" \
				+ "Zoom: mouse wheel\nBack to camp: H\nNames and workers: hold Alt"
	elif _is_rebuilding and _settlement.construction.get_next_tier(_hovered_hex) != null:
		_hover_label.text = _text.describe_next_tier(_hovered_hex)
	else:
		_hover_label.text = _text.describe(_hovered_hex, _placing)


# What the hovered building works, or would work if it were placed there.
func _get_reached_hexes() -> Array[Vector2i]:
	var hexes: Array[Vector2i] = []
	if _hovered_hex == null:
		return hexes
	if _placing is ProjectDef:
		return _placing.get_hexes(_hovered_hex) \
				if _world.projects.can_place(_placing, _hovered_hex, _settlement) else hexes
	var building := _settlement.buildings.get_at(_hovered_hex)
	var definition: BuildingDef = building.definition if building != null \
			else _placing as BuildingDef
	if definition == null or (building == null
			and not _settlement.construction.sites.can_place(definition, _hovered_hex)):
		return hexes
	if definition.get_land_reach() > 0:
		return _get_known_hexes_around(_hovered_hex, definition.get_land_reach())
	if definition.gathering == null or definition.is_mine():
		return hexes
	# Around land that is planted hex by hex, the whole reach matters.
	if definition.gathering.resource_tiles.any(func(tile: TileDef) -> bool:
			return tile.origin == TileDef.Origin.PLANTED):
		return _get_known_hexes_around(_hovered_hex,
				_settlement.land.get_reach(definition, _hovered_hex))
	for spot in _settlement.land.get_spots(definition, _hovered_hex):
		hexes.append(spot.hex)
	return hexes


func _get_known_hexes_around(center: Vector2i, reach: int) -> Array[Vector2i]:
	return HexMath.hexes_in_range(center, reach).filter(func(hex: Vector2i) -> bool:
		return _settlement.map.revealed.has(hex) and hex != center)


## Name, amount and cap, like "Grain 4.5K/10.0K", kept on one line.
func _describe_stock(resource: ResourceDef) -> String:
	return ("%s %s/%s" % [resource.display_name,
			CostText.amount(_settlement.storage.get_amount(resource.id)),
			CostText.amount(_settlement.storage.get_capacity(resource))]).replace(" ", "\u00a0")


func _is_seen(resource: ResourceDef) -> bool:
	return _settlement.storage.known.has(resource.id)


## Everything but the two that have their own line on the left.
func _describe_stocks() -> String:
	var parts := PackedStringArray()
	for resource: ResourceDef in _catalog.resources.values():
		if _settlement.storage.stocked.has(resource.id) and resource != _catalog.rules.travellers.currency \
				and resource != _catalog.rules.travellers.guide_wants:
			parts.append(_describe_stock(resource))
	return ", ".join(parts)


func _describe_settlement() -> String:
	var workforce := _settlement.workforce
	var lines := PackedStringArray(["Workers %d of %d, %d idle. Fields %d" % [workforce.count,
			workforce.get_housing(), workforce.get_idle_count(),
			_settlement.land.count_planted()]])
	var needs := _settlement.upkeep.get_all_needs()
	if not needs.is_empty():
		lines.append("Upkeep " + CostText.per_minute(needs))
	var speed := _settlement.upkeep.get_settlement_speed()
	if speed < 0.995:
		lines.append("Work speed: %d%%" % floori(speed * 100.0))
	var blessing := _world.visits.blessing
	if blessing.is_active():
		var seconds := ceili(blessing.seconds_left)
		lines.append("Blessed: work %s%% faster, %d:%02d left" % [
				CostText.percent(blessing.amount), seconds / 60, seconds % 60])
	return "\n".join(lines)


# Shows the first market, with whoever is there in the side panel.
func _go_to_market() -> void:
	for building in _settlement.buildings.get_all():
		if building.definition.stalls > 0:
			_go_to(building.position)
			return
	for site in _world.projects.get_sites_in(_settlement.region):
		if TravellerVisits.has_stalls(site):
			_go_to(site.position)
			return


func _go_to(hex: Vector2i) -> void:
	_stop_choosing()
	_select(hex)
	_center_on(hex)


func _center_on_settlement() -> void:
	_center_on(_settlement.buildings.center)


## Puts a hex in the middle of the space between the panels.
func _center_on(hex: Vector2i) -> void:
	var view_size := get_viewport().get_visible_rect().size
	var left := _panel.custom_minimum_size.x if _panel.visible else 0.0
	var right := view_size.x - (_craft_panel.custom_minimum_size.x if _craft_panel.visible else 0.0)
	_map_view.show_hex_at(hex, Vector2((left + right) * 0.5, view_size.y * 0.5))
