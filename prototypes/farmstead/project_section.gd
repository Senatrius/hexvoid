class_name ProjectSection extends VBoxContainer
## A great project or wonder in the side panel: how far it is, what it needs and what it will
## give.

signal delivered(share: float)
signal given_up

var _status := Label.new()
var _description := Label.new()
var _quarter_button := Button.new()
var _all_button := Button.new()
var _give_up_button := Button.new()
# The first press only asks, because there is no way back.
var _is_asking := false


func _init() -> void:
	add_child(_status)
	_quarter_button.text = "Deliver a quarter of the stock"
	_quarter_button.pressed.connect(delivered.emit.bind(0.25))
	_all_button.text = "Deliver everything it needs"
	_all_button.pressed.connect(delivered.emit.bind(1.0))
	_give_up_button.add_theme_color_override("font_color", Color("ff9a8a"))
	_give_up_button.pressed.connect(_on_give_up_pressed)
	_give_up_button.mouse_exited.connect(func() -> void: _is_asking = false)
	for button: Button in [_quarter_button, _all_button, _give_up_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 13)
		add_child(button)
	# The buttons come before it, so they are always in sight.
	add_child(_description)
	for label: Label in [_status, _description]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func refresh(world: World, site: ProjectSite) -> void:
	_status.text = describe(site)
	_description.text = site.definition.description
	if not site.is_finished():
		_description.text += "\n\nWhat no longer fits into the stores comes here by itself."
	var storage := world.current.storage
	var can_deliver := site.get_cost().keys().any(func(resource: ResourceDef) -> bool:
		return site.get_missing(resource) > 0.0 and storage.get_amount(resource.id) > 0.0)
	for button: Button in [_quarter_button, _all_button, _give_up_button]:
		button.visible = not site.is_finished()
	# Nobody started it, so nobody can give it up.
	if site.definition is WonderDef:
		_give_up_button.visible = false
	_quarter_button.disabled = not can_deliver
	_all_button.disabled = not can_deliver
	_give_up_button.text = ("Press again: " if _is_asking else "") + "give up, returns %s%%" \
			% CostText.percent(world.catalog.rules.buildings.refund_share)


## The name, and what the stage that is being built still needs.
static func describe(site: ProjectSite) -> String:
	var definition := site.definition
	var lines := PackedStringArray([definition.display_name
			+ (" (in ruins)" if definition is WonderDef and not site.is_finished() else "")])
	if not site.is_finished():
		lines.append("Stage %d of %d: %s, %d%% done altogether" % [site.stage + 1,
				definition.stages.size(), definition.stages[site.stage].display_name.to_lower(),
				floori(site.get_progress() * 100.0)])
		for resource in site.get_cost():
			lines.append("%s: %s of %s" % [resource.display_name,
					CostText.amount(site.delivered.get(resource, 0.0)),
					CostText.amount(site.get_cost()[resource])])
		if not definition.stages[site.stage].opens.is_empty():
			lines.append("After this stage: %s" % definition.stages[site.stage].opens)
	return "\n".join(lines)


func _on_give_up_pressed() -> void:
	if _is_asking:
		given_up.emit()
	_is_asking = not _is_asking
