class_name ResearchOverview extends VBoxContainer
## All known research at a glance, grouped by what it improves.

const GROUP_NAMES: Dictionary[StringName, String] = {
	&"home": "Homes",
	&"gathering": "Gathering",
	&"production": "Production",
}
const GENERAL := "Settlement"

var _headers: Dictionary[String, Label] = {}
var _buttons: Dictionary[ResearchDef, ResearchButton] = {}
var _groups: Dictionary[ResearchDef, String] = {}


func setup(catalog: Catalog, on_bought: Callable) -> void:
	for research: ResearchDef in catalog.research.values():
		_groups[research] = _get_group(research, catalog)
	var names: Array = _groups.values()
	names.sort()
	for group: String in names:
		if _headers.has(group):
			continue
		var header := Label.new()
		header.text = group
		add_child(header)
		_headers[group] = header
		for research in _groups:
			if _groups[research] == group:
				var button := ResearchButton.new()
				button.setup(research, on_bought)
				add_child(button)
				_buttons[research] = button


func refresh(world: World, amount: BuyAmount) -> void:
	var shown: Dictionary[String, bool] = {}
	for research in _buttons:
		_buttons[research].visible = world.research.is_known(research, world.current.storage)
		if _buttons[research].visible:
			_buttons[research].refresh(world, amount)
			shown[_groups[research]] = true
	for group in _headers:
		_headers[group].visible = shown.has(group)


# The first thing it is for names the group.
static func _get_group(research: ResearchDef, catalog: Catalog) -> String:
	for modifier in research.modifiers:
		for target in modifier.targets:
			if GROUP_NAMES.has(target):
				return GROUP_NAMES[target]
			if catalog.buildings.has(target):
				return catalog.buildings[target].display_name
			if catalog.tiles.has(target):
				return catalog.tiles[target].display_name
	return GENERAL
