class_name FightBox extends PanelContainer
## Shows explorers in front of guards: first the question whether to attack, if they
## can't be sure to win, then the fight, with the two moves the player can make.

signal attack_pressed
signal home_pressed

const WIDTH := 460.0
const ODDS_TEXTS: Dictionary[Fight.Odds, String] = {
	Fight.Odds.SURE: "A sure win.",
	Fight.Odds.CLOSE: "It will be close. With good moves you can win.",
	Fight.Odds.HOPELESS: "Too strong for now. You would lose, but weaken them.",
}
const PARTY := Color("8fcb78")
const GUARDS := Color("dc7866")
const CALM := Color(1.0, 1.0, 1.0, 0.85)
const DANGER := Color("ff9a8a")
const CHANCE := Color("ffe08a")

var shield_button := Button.new()
var strike_button := Button.new()
var attack_button := Button.new()
var home_button := Button.new()

var _world: World
var _title := Label.new()
var _status := Label.new()
var _party_bar := ProgressBar.new()
var _guard_bar := ProgressBar.new()


func _init() -> void:
	custom_minimum_size.x = WIDTH
	visible = false
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	add_child(rows)
	for label: Label in [_title, _status]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(label)
	var colors: Dictionary[ProgressBar, Color] = {_party_bar: PARTY, _guard_bar: GUARDS}
	for bar in colors:
		var fill := StyleBoxFlat.new()
		fill.bg_color = colors[bar]
		fill.set_corner_radius_all(4)
		bar.add_theme_stylebox_override(&"fill", fill)
		bar.max_value = 1.0
		bar.step = 0.001
		bar.show_percentage = false
		bar.custom_minimum_size.y = 16.0
		rows.add_child(bar)
	var buttons := HBoxContainer.new()
	rows.add_child(buttons)
	shield_button.text = "Shields up (1)"
	shield_button.pressed.connect(_raise_shields)
	strike_button.text = "Strike (2)"
	strike_button.pressed.connect(_strike)
	attack_button.text = "Attack"
	attack_button.pressed.connect(attack_pressed.emit)
	home_button.text = "Go home"
	home_button.pressed.connect(home_pressed.emit)
	for button: Button in [shield_button, strike_button, attack_button, home_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 36.0
		buttons.add_child(button)


func show_world(world: World) -> void:
	_world = world


# Every frame, because a good move is a matter of half a second.
func _process(_delta: float) -> void:
	var explorers := _world.explorers if _world != null else null
	visible = explorers != null and (explorers.fight != null or explorers.is_waiting)
	if not visible:
		return
	var region := _world.map.get_region(explorers.position)
	var fight := explorers.fight
	for control: Control in [shield_button, strike_button, _party_bar, _guard_bar]:
		control.visible = fight != null
	for control: Control in [attack_button, home_button]:
		control.visible = fight == null
	_title.text = "%d explorers (%d) against %s (%d)" % [explorers.count,
			roundi(explorers.get_party_strength() if fight == null else fight.party_strength),
			region.guard.display_name.to_lower(), roundi(region.guard_strength)]
	if fight == null:
		_say(ODDS_TEXTS[Fight.get_odds(explorers.get_party_strength(), region.guard_strength)],
				CALM)
		return
	_party_bar.value = fight.party_health
	_guard_bar.value = fight.guard_health
	shield_button.disabled = not fight.can_raise_shields()
	strike_button.disabled = not fight.can_strike()
	if fight.shield_left > 0.0:
		_say("Shields are up.", CALM)
	elif fight.off_balance_left > 0.0:
		_say("They are off balance. Strike now!", CHANCE)
	elif fight.is_blow_coming():
		_say("They raise a heavy blow!", DANGER)
	else:
		_say("Hold up the shields when a heavy blow comes, then strike.", CALM)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _world.explorers.fight == null or not event.is_pressed() \
			or event.is_echo():
		return
	match (event as InputEventKey).keycode:
		KEY_1, KEY_KP_1:
			_raise_shields()
		KEY_2, KEY_KP_2:
			_strike()
		_:
			return
	get_viewport().set_input_as_handled()


func _say(text: String, color: Color) -> void:
	_status.text = text
	_status.modulate = color


func _raise_shields() -> void:
	if _world.explorers.fight != null:
		_world.explorers.fight.raise_shields()


func _strike() -> void:
	if _world.explorers.fight != null:
		_world.explorers.fight.strike()
