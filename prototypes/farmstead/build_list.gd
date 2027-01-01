class_name BuildList extends VBoxContainer
## One button for everything that can be placed: planted tiles and buildings. Made
## from the data files, so a new building shows up here without any code.

signal picked(def: DataDef)

var _buttons: Dictionary[DataDef, Button] = {}


func setup(catalog: Catalog) -> void:
	add_theme_constant_override("separation", 2)
	for tile: TileDef in catalog.tiles.values():
		# Forests too, which can be planted once all land is fertile.
		if tile.can_be_planted(true):
			_add_button(tile)
	for building: BuildingDef in catalog.buildings.values():
		# Production has its own list, mines are built by clicking a cave, and better
		# versions are only rebuilt.
		if building.tier <= 1 and building.production == null and not building.is_mine():
			_add_button(building)
	for project: ProjectDef in catalog.projects.values():
		_add_button(project)


func refresh(world: World, placing: DataDef) -> void:
	var construction := world.current.construction
	for def in _buttons:
		var button := _buttons[def]
		if def is ProjectDef:
			button.visible = world.projects.is_available(def)
			button.text = "Cancel placement" if placing == def \
					else "%s (great project)" % def.display_name
			continue
		var cost: Dictionary[ResourceDef, float]
		var can_afford: bool
		if def is TileDef:
			button.visible = construction.is_tile_known(def)
			cost = construction.prices.get_tile_cost(def)
			can_afford = construction.can_afford_tile(def)
		else:
			button.visible = construction.is_known(def)
			cost = construction.prices.get_building_cost(def)
			can_afford = construction.can_afford(def)
		button.text = "Cancel placement" if placing == def \
				else "%s (%s)" % [def.display_name, CostText.cost(cost)]
		button.disabled = placing != def and not can_afford


func _add_button(def: DataDef) -> void:
	var button := Button.new()
	button.custom_minimum_size.y = 28.0
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 13)
	button.tooltip_text = def.description
	button.pressed.connect(picked.emit.bind(def))
	add_child(button)
	_buttons[def] = button
