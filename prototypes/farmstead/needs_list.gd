class_name NeedsList extends VBoxContainer
## What needs the player, at the edge of the map: goods that run short, people who
## work for nothing and people without work. Shows nothing if all is well. What is on it
## is up to [Shortages], [Stalls] and [JobFinder].

signal place_picked(hex: Vector2i)
signal work_given
signal move_pressed

const WIDTH := 330.0
## More would hide the map. The most urgent come first.
const MOST_SHORTAGES := 4
## After a break many stores are full, which is less urgent.
const MOST_STALLS := 2
## Looking at a whole settlement takes a moment, so not with every refresh.
const REFRESH_SECONDS := 1.0
## Planning who could move takes longest, so only with every fifth of those.
const REFRESHES_PER_PLAN := 5

var _shortages: Shortages
var _stalls: Stalls
var _jobs: JobFinder
var _lines: Array[Button] = []
var _more_label := Label.new()
var _work_button := Button.new()
var _move_button := Button.new()
var _timer := Timer.new()
var _refreshes_until_plan := 0


func _init() -> void:
	custom_minimum_size.x = WIDTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in MOST_SHORTAGES + MOST_STALLS:
		var line := _make_button()
		line.pressed.connect(func() -> void: place_picked.emit(line.get_meta(&"hex")))
		_lines.append(line)
		add_child(line)
	# For its tooltip.
	_more_label.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_more_label)
	_work_button = _make_button()
	_work_button.pressed.connect(func() -> void: work_given.emit())
	add_child(_work_button)
	_move_button = _make_button()
	_move_button.pressed.connect(func() -> void: move_pressed.emit())
	add_child(_move_button)
	_timer.wait_time = REFRESH_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(_refresh_lines)
	add_child(_timer)


func show_world(world: World, rules: WorkerRules) -> void:
	_shortages = Shortages.new(world, rules)
	_stalls = Stalls.new(world)
	_jobs = JobFinder.new(world.current, _shortages, rules)
	refresh()


func give_work() -> int:
	return _jobs.give_work()


func move_people() -> int:
	return _jobs.move(_stalls.get_all())


## Everything at once, such as after the player changed something here.
func refresh() -> void:
	_refreshes_until_plan = 0
	_refresh_lines()


func _refresh_lines() -> void:
	if _shortages == null or not is_visible_in_tree():
		return
	var shortages := _shortages.get_all()
	var stalls := _stalls.get_all()
	var shown_shortages := mini(shortages.size(), MOST_SHORTAGES)
	var shown_count := shown_shortages + mini(stalls.size(), MOST_STALLS)
	for i in _lines.size():
		_lines[i].visible = i < shown_count
		if i < shown_shortages:
			_show_line(_lines[i], describe(shortages[i]), shortages[i].maker)
		elif i < shown_count:
			var stall := stalls[i - shown_shortages]
			_show_line(_lines[i], describe_stall(stall), stall.places[0])
	var others: Array = shortages.slice(MOST_SHORTAGES).map(describe) \
			+ stalls.slice(MOST_STALLS).map(describe_stall)
	_more_label.visible = not others.is_empty()
	_more_label.text = "and %d more" % others.size()
	_more_label.tooltip_text = "\n".join(others)
	_show_jobs(_jobs.plan(shortages))
	_refreshes_until_plan -= 1
	if _refreshes_until_plan < 0:
		_refreshes_until_plan = REFRESHES_PER_PLAN - 1
		_show_moves(_jobs.plan_moves(stalls, shortages))


static func describe(shortage: Shortages.Shortage) -> String:
	var goods := shortage.resource.display_name
	var text := "%s will run out in %d min." % [goods, ceili(shortage.minutes)]
	if shortage.minutes <= 0.0:
		var is_little := shortage.cause == Shortages.Cause.TOO_LITTLE
		text = ("Not enough %s." if is_little else "There is no %s.") % goods.to_lower()
	match shortage.cause:
		Shortages.Cause.NOBODY_WORKS:
			return text + " Nobody works in the %s." \
					% shortage.maker.definition.display_name.to_lower()
		Shortages.Cause.NO_MAKER:
			return text + " Nothing here makes it."
	return text


static func describe_stall(stall: Stalls.Stall) -> String:
	return "Stores full of %s: %s for nothing." % [stall.resource.display_name.to_lower(),
			"1 person works" if stall.idle_count == 1 else "%d people work" % stall.idle_count]


# [param place] is where the line leads, or null.
func _show_line(line: Button, text: String, place: BuildingInstance) -> void:
	line.text = text
	line.disabled = place == null
	line.set_meta(&"hex", RegionMap.NOWHERE if place == null else place.position)
	line.tooltip_text = "" if place == null else "Go to the %s" \
			% place.definition.display_name.to_lower()


func _show_jobs(planned: Array[BuildingInstance]) -> void:
	_work_button.visible = not planned.is_empty()
	_work_button.text = "Give %s work" % ("1 idle person" if planned.size() == 1
			else "%d idle people" % planned.size())
	_work_button.tooltip_text = "Where they are needed most: %s.\n" % _count_places(planned) \
			+ "Everyone who has work stays where they are."


func _show_moves(moves: Array[JobFinder.Move]) -> void:
	_move_button.visible = not moves.is_empty()
	_move_button.text = "Move %s to useful work" % ("1 person" if moves.size() == 1
			else "%d people" % moves.size())
	var from: Array[BuildingInstance] = []
	var to: Array[BuildingInstance] = []
	for move in moves:
		from.append(move.from)
		to.append(move.to)
	_move_button.tooltip_text = "Only people who work for nothing.\nFrom: %s.\nTo: %s." \
			% [_count_places(from), _count_places(to)]


# One entry in [param buildings] for each person.
static func _count_places(buildings: Array[BuildingInstance]) -> String:
	var counts: Dictionary[String, int] = {}
	for building in buildings:
		var place := building.definition.display_name.to_lower()
		counts[place] = counts.get(place, 0) + 1
	var parts := PackedStringArray()
	for place in counts:
		parts.append("%d in the %s" % [counts[place], place])
	return ", ".join(parts)


static func _make_button() -> Button:
	var button := Button.new()
	button.visible = false
	# A line that leads nowhere is just as important.
	button.add_theme_color_override("font_disabled_color", button.get_theme_color("font_color"))
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button
