class_name ExplorerBox extends VBoxContainer
## Sends explorers out, tells how they are doing, and gives them new orders on the way.

signal sent(explorers: int, region: WorldRegion)
signal redirected(region: WorldRegion)
signal called_home

var workers_row := StepperRow.new()
var look_around_check := CheckBox.new()
var go_button := Button.new()
var home_button := Button.new()

var _explorers := 0
var _party: Explorers
var _region: WorldRegion
var _is_out := false
var _status := Label.new()
var _trip := Label.new()
var _finds := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 8)
	workers_row.added.connect(func() -> void: _explorers += 1)
	workers_row.removed.connect(func() -> void: _explorers -= 1)
	look_around_check.text = "Then explore on their own"
	look_around_check.tooltip_text = "They go on to other places and unknown land, as long " \
			+ "as their rations also last for the way home."
	look_around_check.toggled.connect(func(is_on: bool) -> void:
		_party.looks_around = is_on)
	go_button.pressed.connect(_on_go_pressed)
	home_button.text = "Call them home"
	home_button.pressed.connect(called_home.emit)
	for label: Label in [_status, _trip, _finds]:
		label.add_theme_font_size_override("font_size", 14)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for button: Button in [look_around_check, go_button, home_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 60.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_finds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_finds)
	for control: Control in [_status, workers_row, look_around_check, _trip, go_button,
			home_button, scroll]:
		add_child(control)


## [param region] is the picked one, or null.
func refresh(world: World, region: WorldRegion) -> void:
	_region = region
	var explorers := world.explorers
	_party = explorers
	_is_out = explorers.is_out()
	look_around_check.set_pressed_no_signal(explorers.looks_around)
	workers_row.visible = not _is_out
	home_button.visible = _is_out and not explorers.is_returning and explorers.fight == null
	_status.visible = _is_out or region == null
	if _is_out:
		_refresh_party(world)
	else:
		_refresh_plan(world)


func _refresh_plan(world: World) -> void:
	var explorers := world.explorers
	var idle := world.current.workforce.get_idle_count()
	var most := mini(idle, world.catalog.rules.explorers.most_explorers)
	_explorers = mini(_explorers, most)
	_status.text = "Explorers go where nobody has been and look into every \"?\" on their way. " \
			+ "The more go, the more they can carry."
	workers_row.show_state("Explorers, %d idle" % idle, _explorers > 0, _explorers < most,
			str(_explorers))
	go_button.text = "Send them for %s" % CostText.cost(explorers.get_cost(maxi(_explorers, 1)))
	go_button.disabled = _region == null \
			or not explorers.can_send(_explorers, _region.hex, world.current)
	var arms := explorers.pick_arms(_explorers, world.current.storage)
	var strength := explorers.get_strength(_explorers, arms)
	_trip.text = _describe_trip(explorers, world.current.region, explorers.get_full_rations())
	if _explorers > 0:
		_trip.text += "\nStrength %d, with %s." % [roundi(strength),
				"bare hands" if arms.is_empty() else CostText.cost(arms)]
	_trip.text += _describe_guards(strength)
	_finds.text = "" if world.relics.is_empty() \
			else "Relics at home:\n" + "\n".join(_describe_relics(world.relics))


func _refresh_party(world: World) -> void:
	var explorers := world.explorers
	_status.text = "%d explorers are %s. Rations: %d of %d. Strength: %d." % [explorers.count,
			_describe_doing(explorers), explorers.rations, explorers.most_rations,
			roundi(explorers.get_party_strength())]
	go_button.text = "Go there now"
	go_button.disabled = _region == null or not explorers.can_go_to(_region.hex)
	_trip.text = _describe_trip(explorers, explorers.home, explorers.rations) \
			+ _describe_guards(explorers.get_party_strength())
	var finds := explorers.finds
	var lines := _describe_relics(finds.relics)
	if not finds.goods.is_empty():
		lines.append(CostText.cost(finds.goods))
	_finds.text = "They carry nothing yet." if finds.is_empty() \
			else "They carry:\n" + "\n".join(lines)
	if explorers.room <= 0.0:
		_finds.text += "\nThey can't carry any more goods."


static func _describe_doing(explorers: Explorers) -> String:
	if explorers.fight != null:
		return "fighting"
	if explorers.is_waiting:
		return "waiting for you"
	return "on their way home" if explorers.is_returning else "out there"


# Only what somebody has seen up close.
func _describe_guards(strength: float) -> String:
	if _region == null or _region.guard == null or not _region.is_scouted \
			or not _region.has_finds():
		return ""
	return "\n%s: %s" % [_region.guard.display_name,
			FightBox.ODDS_TEXTS[Fight.get_odds(strength, _region.guard_strength)]]


static func _describe_relics(relics: Array[PlaceDef]) -> PackedStringArray:
	var lines := PackedStringArray()
	for relic in relics:
		lines.append("%s: %s." % [relic.display_name, relic.description])
	return lines


func _describe_trip(explorers: Explorers, from: Vector2i, rations: float) -> String:
	if _region == null:
		return "Pick a region to send them there."
	if _region.hex == (explorers.position if _is_out else from):
		return "They are here." if _is_out else "Pick another region to send them there."
	var needed := explorers.get_needed_rations(_region.hex, from)
	if needed < 0:
		return "There is no way there."
	return "There and back to safety takes %d of their %d rations%s" % [needed, rations,
			"." if needed <= rations else ". That is too far."]


func _on_go_pressed() -> void:
	if _is_out:
		redirected.emit(_region)
	else:
		sent.emit(_explorers, _region)
