class_name DelveBox extends VBoxContainer
## Sends people down into the picked delve, tells how they are doing, and lists the
## treasures the player has.

signal sent(people: int, region: WorldRegion)
signal called_home
signal camp_ordered(region: WorldRegion)
signal hold_switched(holds: bool)

const NOTHING_PICKED := "Pick a place to delve into on the map. Explorers and scouts find " \
		+ "them: old mines, ice caves, desert tombs and overgrown ruins."
const DOING_TEXTS: Dictionary[Delves.Doing, String] = {
	Delves.Doing.TRAVELLING: "on their way there",
	Delves.Doing.SEARCHING: "searching floor %d",
	Delves.Doing.RESTING: "resting on floor %d",
	Delves.Doing.FIGHTING: "fighting on floor %d",
	Delves.Doing.WAITING: "waiting for you on floor %d",
	Delves.Doing.GOING_HOME: "on their way home",
}

var people_row := StepperRow.new()
var hold_tick := TickBox.new()
var send_button := Button.new()
var home_button := Button.new()
var camp_button := Button.new()

var _people := 0
var _region: WorldRegion
var _about := Label.new()
var _party := Label.new()
var _treasures := Label.new()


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
	people_row.added.connect(func() -> void: _people += 1)
	people_row.removed.connect(func() -> void: _people -= 1)
	hold_tick.text = "Stay on the deepest floor they can hold until their food runs out"
	hold_tick.tooltip_text = "For when you are away. Otherwise they go as deep as they can, " \
			+ "and wait for you before a guardian that you could help them beat."
	hold_tick.toggled.connect(hold_switched.emit)
	send_button.pressed.connect(func() -> void: sent.emit(_people, _region))
	home_button.text = "Call them home"
	home_button.pressed.connect(called_home.emit)
	camp_button.pressed.connect(func() -> void: camp_ordered.emit(_region))
	for label: Label in [_about, _party, _treasures]:
		label.add_theme_font_size_override("font_size", 14)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for button: Button in [send_button, home_button, camp_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 14)
	hold_tick.add_theme_font_size_override("font_size", 14)
	for control: Control in [_about, camp_button, people_row, hold_tick, _party, send_button,
			home_button, _treasures]:
		rows.add_child(control)


## [param region] is the picked one, or null.
func refresh(world: World, region: WorldRegion) -> void:
	_region = region
	var delves := world.delves
	var delve := region.get_delve() if region != null and region.is_scouted else null
	_about.text = NOTHING_PICKED if delve == null else _describe_delve(world, region)
	camp_button.visible = delve != null and delves.has_room_for_camp(region)
	if camp_button.visible:
		camp_button.text = "Set up a camp behind floor %d for %s" % [
				delves.get_start_floor(region) + delve.guardian_every,
				CostText.cost(delves.get_camp_cost(region))]
		camp_button.disabled = not delves.can_build_camp(region, world)
	hold_tick.visible = delve != null or delves.is_out()
	hold_tick.set_pressed_no_signal(delves.holds)
	people_row.visible = delve != null and not delves.is_out()
	send_button.visible = people_row.visible
	home_button.visible = delves.is_out() and not delves.is_returning and delves.fight == null
	_party.visible = delves.is_out() or delve != null
	if delves.is_out():
		_party.text = _describe_party(world)
	elif delve != null:
		_refresh_plan(world, region)
	_treasures.text = _describe_treasures(world)


func _describe_delve(world: World, region: WorldRegion) -> String:
	var delves := world.delves
	var delve := region.get_delve()
	var site := delves.get_site(region.hex)
	var lines := PackedStringArray()
	lines.append("Nobody has been down there yet." if site.deepest == 0
			else "The guardian of floor %d is beaten." % site.deepest)
	if site.camps > 0:
		lines.append("The camp behind floor %d is where people start." % delves.get_start_floor(region))
	var found := delve.treasures.filter(world.treasures.has)
	lines.append("Kinds of treasure found: %d of %d." % [found.size(), delve.treasures.size()])
	var first := delves.get_start_floor(region) + 1
	lines.append("Strength on floor %d: %d." % [first, roundi(delves.get_strength_on(region, first))])
	var next := site.deepest + delve.guardian_every
	lines.append("%s waits on floor %d: %d." % [delve.get_guard(next, true).display_name,
			next, roundi(delves.get_strength_on(region, next))])
	return "\n".join(lines)


func _refresh_plan(world: World, region: WorldRegion) -> void:
	var delves := world.delves
	var idle := world.current.workforce.get_idle_count()
	var most := mini(idle, world.catalog.rules.explorers.most_explorers)
	_people = mini(_people, most)
	people_row.show_state("People, %d idle" % idle, _people > 0, _people < most, str(_people))
	var people := maxi(_people, 1)
	var floors := floori(delves.get_floor_rations(region, world.current.region))
	var cost := delves.get_cost(people, region, world.current)
	send_button.text = "Send them for %s" % CostText.cost(cost)
	send_button.disabled = not delves.can_send(_people, region, world)
	if floors < 1:
		_party.text = "That is too far for their rations."
		return
	var lines := PackedStringArray(["Their food lasts for %d floors or rests below." % floors])
	if _people > 0:
		var arms := delves.pick_arms(_people, world.current.storage)
		lines.append("Strength %d, with %s." % [roundi(delves.get_strength(_people, arms)),
				"bare hands" if arms.is_empty() else CostText.cost(arms)])
	var delve := region.get_delve()
	if delve.supply != null and cost.get(delve.supply, 0.0) \
			< delves.get_wanted_supplies(people, region, world.current.region):
		lines.append("There isn't enough %s for all of it. Without it they are %s%% weaker." % [
				CostText.resource_name(delve.supply),
				CostText.percent(1.0 - delve.strength_without)])
	_party.text = "\n".join(lines)


func _describe_party(world: World) -> String:
	var delves := world.delves
	var doing := DOING_TEXTS[delves.get_doing()]
	if doing.contains("%d"):
		doing = doing % delves.floor_number
	var lines := PackedStringArray(["%d people are %s. Strength %d, health %s%%." % [
			delves.count, doing, roundi(delves.get_party_strength()),
			CostText.percent(snappedf(delves.health, 0.01))]])
	if delves.journey != null:
		lines.append("%s left." % RegionText.duration(delves.journey.seconds_left))
	else:
		lines.append("Food for %d more floors or rests." % floori(delves.rations))
	if not delves.finds.goods.is_empty():
		lines.append("They carry %s." % CostText.cost(delves.finds.goods))
	for treasure in delves.finds.treasures:
		lines.append("They found: %s" % treasure.display_name)
	return "\n".join(lines)


static func _describe_treasures(world: World) -> String:
	var treasures := world.treasures
	if treasures.get_all().is_empty():
		return "Treasures make one building better. Guardians keep the first ones."
	var lines := PackedStringArray(["Treasures at home. Click a building to put one in:"])
	for treasure in treasures.get_all():
		var spot := treasures.get_spot(treasure)
		lines.append("%s %d (%d more for the next level): %s, %s." % [treasure.display_name,
				treasures.get_level(treasure), treasures.get_missing(treasure),
				treasure.describe(treasures.get_level(treasure)).to_lower(),
				"not in use" if spot == null else "in use"])
	return "\n".join(lines)
