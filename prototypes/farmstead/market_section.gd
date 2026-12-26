class_name MarketSection extends VBoxContainer
## The travellers at the market, shown with the market itself.

signal accepted(visit: Visit)
signal sent_away(visit: Visit)

var _status := Label.new()
var _boxes: Array[TravellerBox] = []


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 14)
	add_child(_status)


func refresh(world: World) -> void:
	var here := world.visits.get_visits_in(world.current.region)
	var stalls := TravellerVisits.get_stall_count(world.current)
	_status.text = "Nobody is here right now. Travellers come by while you play." if here.is_empty() \
			else "%d of %d stalls taken" % [here.size(), stalls]
	while _boxes.size() < here.size():
		_add_box()
	for i in _boxes.size():
		_boxes[i].refresh(world, here[i] if i < here.size() else null)


func _add_box() -> void:
	var box := TravellerBox.new()
	box.accepted.connect(accepted.emit)
	box.sent_away.connect(sent_away.emit)
	add_child(box)
	_boxes.append(box)
