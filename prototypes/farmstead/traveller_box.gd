class_name TravellerBox extends PanelContainer
## One traveller at the market: who they are, what they offer and what they want.

signal accepted(visit: Visit)
signal sent_away(visit: Visit)

var _visit: Visit

var _label := Label.new()
var _accept_button := Button.new()
var _send_away_button := Button.new()


func _init() -> void:
	visible = false
	var rows := VBoxContainer.new()
	add_child(rows)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 14)
	rows.add_child(_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(buttons)
	_accept_button.text = "Accept"
	_accept_button.pressed.connect(func() -> void: accepted.emit(_visit))
	_send_away_button.text = "Send away"
	_send_away_button.pressed.connect(func() -> void: sent_away.emit(_visit))
	for button: Button in [_accept_button, _send_away_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(100.0, 28.0)
		buttons.add_child(button)


## [param visit] is null for an empty stall.
func refresh(world: World, visit: Visit) -> void:
	_visit = visit
	visible = visit != null
	if visit == null:
		return
	var memory := world.visits.get_memory(visit.definition, visit.person)
	var lines := PackedStringArray([visit.definition.greet(visit.person, memory.visits) + "."])
	if memory.goodwill > 0:
		lines.append("Remembers you kindly: better prices")
	elif memory.goodwill < 0:
		lines.append("Remembers being sent away: worse prices")
	lines.append("Offers: " + _describe_offer(visit, world.current.buildings.center))
	lines.append("Asks for: " + CostText.cost(visit.wants))
	if not _has_room_for(visit.gives, world.current.storage):
		lines.append("Your stores have no room for all of it")
	var seconds := ceili(visit.seconds_left)
	lines.append("Leaves in %d:%02d" % [seconds / 60, seconds % 60])
	_label.text = "\n".join(lines)
	_accept_button.disabled = not world.visits.can_accept(visit, world.current)
	_accept_button.tooltip_text = ""
	if visit.joins_as_worker and not world.current.workforce.has_room():
		_accept_button.tooltip_text = "No free room in a home"
	elif _accept_button.disabled:
		_accept_button.tooltip_text = "Not enough in stock"


static func _has_room_for(goods: Dictionary[ResourceDef, float], storage: CampStorage) -> bool:
	return goods.keys().all(func(resource: ResourceDef) -> bool:
		return storage.get_room(resource) >= goods[resource])


static func _describe_offer(visit: Visit, camp: Vector2i) -> String:
	var offers := PackedStringArray()
	if visit.joins_as_worker:
		offers.append("joins as a worker")
	if not visit.gives.is_empty():
		offers.append(CostText.cost(visit.gives))
	if visit.reveal_hex != RegionMap.NOWHERE:
		offers.append("shows a hidden place %d hexes from the camp"
				% HexMath.distance(visit.reveal_hex, camp))
	if visit.cave_hex != RegionMap.NOWHERE:
		offers.append("explores a cave %d hexes from the camp"
				% HexMath.distance(visit.cave_hex, camp))
	if visit.blessing > 0.0:
		offers.append("a blessing: every worker %s%% faster for %d minutes" % [
				CostText.percent(visit.blessing), roundi(visit.blessing_seconds / 60.0)])
	return ", ".join(offers)
