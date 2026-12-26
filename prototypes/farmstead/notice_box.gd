class_name NoticeBox extends PanelContainer
## News at the top of the map that hides itself after a while.

const SECONDS := 20.0

var _label := Label.new()
var _timer := Timer.new()
var _found: PackedStringArray = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 17)
	add_child(_label)
	_timer.one_shot = true
	_timer.timeout.connect(hide)
	add_child(_timer)


## Several found at once, as from a watchtower, are named together.
func show_landmark(landmark: LandmarkDef) -> void:
	var named := _with_article(landmark.display_name.to_lower())
	if visible and not _found.is_empty():
		_found.append(named)
		_label.text = "You found %s and %s! Point at them to see what they do." % [
				", ".join(_found.slice(0, _found.size() - 1)), _found[_found.size() - 1]]
	else:
		_found = [named]
		_label.text = "You found %s! %s." % [named, landmark.description]
	visible = true
	_timer.start(SECONDS)


## Any other news.
func show_text(text: String) -> void:
	_found = []
	_label.text = text
	visible = true
	_timer.start(SECONDS)


static func _with_article(text: String) -> String:
	return ("an " if text.left(1) in ["a", "e", "i", "o", "u"] else "a ") + text
