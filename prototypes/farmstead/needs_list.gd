class_name NeedsList extends VBoxContainer
## What needs the player, at the edge of the map: goods that run short and people
## without work. Shows nothing if all is well. What is on it is up to [Shortages] and
## [JobFinder].

signal place_picked(hex: Vector2i)
signal work_given

const WIDTH := 330.0
## More would hide the map. The most urgent come first.
const MOST_LINES := 4
## Looking at a whole settlement takes a moment, so not with every refresh.
const REFRESH_SECONDS := 1.0

var _shortages: Shortages
var _jobs: JobFinder
var _lines: Array[Button] = []
var _more_label := Label.new()
var _work_button := Button.new()
var _timer := Timer.new()


func _init() -> void:
	custom_minimum_size.x = WIDTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in MOST_LINES:
		var line := _make_button()
		line.pressed.connect(func() -> void: place_picked.emit(line.get_meta(&"hex")))
		_lines.append(line)
		add_child(line)
	_more_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_more_label)
	_work_button = _make_button()
	_work_button.pressed.connect(func() -> void: work_given.emit())
	add_child(_work_button)
	_timer.wait_time = REFRESH_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(refresh)
	add_child(_timer)


func show_world(world: World, rules: WorkerRules) -> void:
	_shortages = Shortages.new(world, rules)
	_jobs = JobFinder.new(world.current, _shortages, rules)
	refresh()


func give_work() -> int:
	return _jobs.give_work()


func refresh() -> void:
	if _shortages == null or not is_visible_in_tree():
		return
	var shortages := _shortages.get_all()
	for i in _lines.size():
		_lines[i].visible = i < shortages.size()
		if _lines[i].visible:
			_show_shortage(_lines[i], shortages[i])
	_more_label.visible = shortages.size() > _lines.size()
	_more_label.text = "and %d more" % (shortages.size() - _lines.size())
	_show_jobs(_jobs.plan(shortages))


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


func _show_shortage(line: Button, shortage: Shortages.Shortage) -> void:
	line.text = describe(shortage)
	line.disabled = shortage.maker == null
	line.set_meta(&"hex", RegionMap.NOWHERE if shortage.maker == null else shortage.maker.position)
	line.tooltip_text = "" if shortage.maker == null else "Go to the %s" \
			% shortage.maker.definition.display_name.to_lower()


func _show_jobs(planned: Array[BuildingInstance]) -> void:
	_work_button.visible = not planned.is_empty()
	_work_button.text = "Give %s work" % ("1 idle person" if planned.size() == 1
			else "%d idle people" % planned.size())
	var counts: Dictionary[String, int] = {}
	for building in planned:
		var place := building.definition.display_name.to_lower()
		counts[place] = counts.get(place, 0) + 1
	var parts := PackedStringArray()
	for place in counts:
		parts.append("%d in the %s" % [counts[place], place])
	_work_button.tooltip_text = "Where they are needed most: %s.\n" % ", ".join(parts) \
			+ "Everyone who has work stays where they are."


static func _make_button() -> Button:
	var button := Button.new()
	button.visible = false
	# A line that leads nowhere is just as important.
	button.add_theme_color_override("font_disabled_color", button.get_theme_color("font_color"))
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button
