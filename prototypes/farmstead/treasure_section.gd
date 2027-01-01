class_name TreasureSection extends VBoxContainer
## The treasure in the selected building, and which others could go there. Shows once the
## player has one that fits.

## [param treasure] is null if it should be taken out.
signal picked(treasure: TreasureDef)

var choice := OptionButton.new()

var _effect := Label.new()
var _treasures: Array[TreasureDef] = []
var _texts := PackedStringArray()


func _init() -> void:
	choice.focus_mode = Control.FOCUS_NONE
	choice.add_theme_font_size_override("font_size", 14)
	choice.fit_to_longest_item = false
	choice.clip_text = true
	choice.item_selected.connect(func(index: int) -> void:
		picked.emit(null if index == 0 else _treasures[index - 1]))
	_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect.add_theme_font_size_override("font_size", 14)
	add_child(choice)
	add_child(_effect)


## [param building] may be null.
func refresh(world: World, building: BuildingInstance) -> void:
	var treasures := world.treasures
	var fitting: Array[TreasureDef] = []
	if building != null:
		fitting = treasures.get_fitting(building.definition)
	visible = not fitting.is_empty()
	if not visible:
		return
	var texts := PackedStringArray(["No treasure in here"])
	for treasure in fitting:
		texts.append(_describe(world, treasure))
	# Only when something changed, or an open list would close.
	if texts != _texts:
		_texts = texts
		_treasures = fitting
		choice.clear()
		for text in texts:
			choice.add_item(text)
	var current := treasures.get_at(world.current.region, building.position)
	choice.selected = _treasures.find(current) + 1
	_effect.visible = current != null
	if current != null:
		_effect.text = current.describe(treasures.get_level(current)) + "."


static func _describe(world: World, treasure: TreasureDef) -> String:
	var spot := world.treasures.get_spot(treasure)
	var place := ""
	if spot != null:
		var settlement := world.get_settlement(spot.region)
		place = ", now in: %s" % settlement.buildings.get_at(spot.hex).definition.display_name
		if settlement != world.current:
			place += " in %s" % world.get_settlement_name(settlement)
	return "%s %d: %s%s" % [treasure.display_name, world.treasures.get_level(treasure),
			treasure.describe(world.treasures.get_level(treasure)), place]
