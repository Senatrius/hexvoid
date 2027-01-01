class_name MegaprojectBox extends VBoxContainer
## What is being built on the map of the world, what the settlement on screen sends there,
## and what could be started in the picked region.

signal started(definition: MegaprojectDef, region: WorldRegion)
signal work_picked(site: MegaprojectSite)
signal wagon_added
signal wagon_removed
signal share_picked(share: float)

const OBSTACLE_TEXTS: Dictionary[Megaprojects.Obstacle, String] = {
	Megaprojects.Obstacle.UNKNOWN_LAND: "not all of the land around it is scouted",
	Megaprojects.Obstacle.SEA: "there is sea in the way",
	Megaprojects.Obstacle.TAKEN: "there is something in the way: a settlement, an outpost, a "
			+ "wonder or something explorers could find",
	Megaprojects.Obstacle.NO_WAY: "there is no way there",
	Megaprojects.Obstacle.INLAND: "it has to touch the sea",
}

var wagons_row := StepperRow.new()
var share_choice := OptionButton.new()

var _about := Label.new()
var _supplies := VBoxContainer.new()
var _line_label := Label.new()
var _waiting := VBoxContainer.new()
var _offers := VBoxContainer.new()
var _region: WorldRegion
var _offer_buttons: Dictionary[MegaprojectDef, Button] = {}
var _offer_labels: Dictionary[MegaprojectDef, Label] = {}
var _waiting_buttons: Dictionary[MegaprojectSite, Button] = {}


func _init() -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 120.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	for label: Label in [_about, _line_label]:
		_style(label)
	wagons_row.added.connect(wagon_added.emit)
	wagons_row.removed.connect(wagon_removed.emit)
	for share in SupplyLine.SHARES:
		share_choice.add_item("Send only what no longer fits here" if share >= 1.0
				else "Send what is above %s%% of the stores" % CostText.percent(share))
	share_choice.item_selected.connect(func(index: int) -> void:
		share_picked.emit(SupplyLine.SHARES[index]))
	share_choice.focus_mode = Control.FOCUS_NONE
	share_choice.add_theme_font_size_override("font_size", 14)
	share_choice.fit_to_longest_item = false
	share_choice.clip_text = true
	for control: Control in [wagons_row, share_choice, _line_label]:
		_supplies.add_child(control)
	for control: Control in [_about, _supplies, _waiting, _offers]:
		rows.add_child(control)


## [param region] is the picked one, or null.
func refresh(world: World, region: WorldRegion) -> void:
	_region = region
	var site := world.megaprojects.get_current()
	_about.text = "Nothing is being built out here. Every settlement can send goods for it, " \
			+ "and everything takes more than one of them has." if site == null \
			else _describe_site(world, site)
	var line := world.megaprojects.get_line(world.current.region)
	_supplies.visible = site != null or line.is_active()
	if _supplies.visible:
		_refresh_supplies(world, line)
	_refresh_waiting(world)
	_refresh_offers(world)


## How many things the player could start.
func count_offers() -> int:
	return _offer_buttons.size()


func _describe_site(world: World, site: MegaprojectSite) -> String:
	var lines := PackedStringArray(["%s: %s%% done" % [
			_name_site(world, site), CostText.percent(site.get_progress())]])
	for part in site.parts:
		var title := part.display_name if not part.display_name.is_empty() \
				else world.map.get_region(part.region).get_title()
		if part.is_finished():
			lines.append("%s: done" % title)
			continue
		var goods := PackedStringArray()
		for resource in part.cost:
			goods.append("%s of %s %s" % [CostText.amount(part.delivered.get(resource, 0.0)),
					CostText.amount(part.cost[resource]), CostText.resource_name(resource)])
		lines.append("%s: %s" % [title, ", ".join(goods)])
	return "\n".join(lines)


func _name_site(world: World, site: MegaprojectSite) -> String:
	if site.definition.kind != MegaprojectDef.Kind.ROAD:
		return site.definition.display_name
	return "%s, %s to %s" % [site.definition.display_name,
			world.get_settlement_name(world.get_settlement(site.position)),
			world.get_settlement_name(world.get_settlement(site.end))]


func _refresh_supplies(world: World, line: SupplyLine) -> void:
	var home_name := world.get_settlement_name(world.current)
	wagons_row.show_state("Wagons from %s" % home_name, line.wagons > 0,
			world.trade.get_free_wagons() > 0 or line.wagons < line.wagons_out, str(line.wagons))
	share_choice.selected = SupplyLine.SHARES.find(line.kept_share)
	var lines := PackedStringArray()
	if line.journey != null:
		lines.append("%s, %s left" % ["Coming back" if line.is_returning
				else "On the way with %s" % CostText.cost(line.cargo),
				RegionText.duration(line.journey.seconds_left)])
	elif line.wagons > 0:
		lines.append("Waiting for enough to send")
	else:
		lines.append("Give it wagons. Then whatever no longer fits into full stores here "
				+ "waits for them in a yard, and nothing is lost.")
	if not line.yard.is_empty():
		lines.append("In the yard: %s" % CostText.cost(line.yard))
	var seconds := world.megaprojects.get_seconds(world.current.region)
	if is_finite(seconds) and seconds > 0.0:
		lines.append("One way takes %s" % RegionText.duration(seconds))
	_line_label.text = "\n".join(lines)


func _refresh_waiting(world: World) -> void:
	var waiting := world.megaprojects.sites.slice(1)
	for site: MegaprojectSite in _waiting_buttons.keys():
		if not waiting.has(site):
			_waiting_buttons[site].queue_free()
			_waiting_buttons.erase(site)
	for site: MegaprojectSite in waiting:
		if not _waiting_buttons.has(site):
			_waiting_buttons[site] = _add_button(_waiting, work_picked.emit.bind(site))
		_waiting_buttons[site].text = "Go on with %s (%s%% done)" % [
				_name_site(world, site), CostText.percent(site.get_progress())]


func _refresh_offers(world: World) -> void:
	var available := world.megaprojects.get_available()
	for definition in available:
		if not _offer_buttons.has(definition):
			_offer_labels[definition] = Label.new()
			_style(_offer_labels[definition])
			_offers.add_child(_offer_labels[definition])
			_offer_buttons[definition] = _add_button(_offers, func() -> void:
				started.emit(definition, _region))
	for definition in _offer_buttons:
		var is_shown := available.has(definition)
		_offer_labels[definition].visible = is_shown
		_offer_buttons[definition].visible = is_shown
		if is_shown:
			_refresh_offer(world, definition)


func _refresh_offer(world: World, definition: MegaprojectDef) -> void:
	var button := _offer_buttons[definition]
	var label := _offer_labels[definition]
	label.text = "%s\n%s." % [definition.display_name, definition.description]
	if definition.kind == MegaprojectDef.Kind.ROAD:
		_refresh_road(world, definition, button, label)
		return
	label.text += "\nTakes %s." % CostText.cost(definition.get_whole_cost())
	var obstacle := Megaprojects.Obstacle.NONE if _region == null \
			else world.megaprojects.get_obstacle(definition, _region.hex, world)
	button.disabled = _region == null or obstacle != Megaprojects.Obstacle.NONE
	button.text = "Pick a region with free land all around it" if _region == null \
			else "Build it here" if obstacle == Megaprojects.Obstacle.NONE \
			else "Not here: %s" % OBSTACLE_TEXTS[obstacle]


func _refresh_road(world: World, definition: MegaprojectDef, button: Button, label: Label) -> void:
	var here := world.current.region
	label.text += "\nIt joins %d settlements so far." % (
			world.megaprojects.count_joined(here, world) if world.map.has_road(here) else 0)
	button.disabled = true
	if _region == null or _region.hex == here or world.get_settlement(_region.hex) == null:
		button.text = "Pick another settlement to build a road there"
	elif world.map.get_joined(here).has(_region.hex):
		button.text = "%s is joined already" % _region.get_title()
	elif not world.megaprojects.can_start_road(definition, here, _region.hex, world):
		button.text = "No road can be built there now"
	else:
		var plan := world.megaprojects.plan_road(definition, here, _region.hex)
		var price := 0
		for hex in plan:
			price += plan[hex]
		button.disabled = false
		button.text = "Build a road to %s over %d regions for %s" % [_region.get_title(),
				plan.size(), CostText.cost(Amounts.times(definition.region_cost, price))]


func _add_button(parent: Control, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button


static func _style(label: Label) -> void:
	label.add_theme_font_size_override("font_size", 14)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
