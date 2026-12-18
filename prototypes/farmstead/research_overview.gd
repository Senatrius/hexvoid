class_name ResearchOverview
extends VBoxContainer
## All known research at a glance, grouped by the building it improves.

const PLACE_NAMES: Dictionary[ResearchDefinition.Place, String] = {
	ResearchDefinition.Place.FARMSTEADS: "Farmsteads",
	ResearchDefinition.Place.LUMBER_CAMPS: "Lumber camps",
	ResearchDefinition.Place.MINES: "Mines",
	ResearchDefinition.Place.HOMES: "Homes",
	ResearchDefinition.Place.CRAFT_BUILDINGS: "Craft buildings",
	ResearchDefinition.Place.CARRIERS: "Carriers",
}

var _headers: Dictionary[ResearchDefinition.Place, Label] = {}
var _buttons: Dictionary[ResearchDefinition, ResearchButton] = {}


func setup(all_research: Array[ResearchDefinition], on_bought: Callable) -> void:
	for place in PLACE_NAMES:
		var header := Label.new()
		header.text = PLACE_NAMES[place]
		add_child(header)
		_headers[place] = header
		for research in all_research:
			if research.place == place:
				var button := ResearchButton.new()
				button.setup(research, on_bought)
				add_child(button)
				_buttons[research] = button


func refresh(sim: FarmSim, amount: BuyAmount) -> void:
	for place in _headers:
		_headers[place].visible = false
	for research in _buttons:
		_buttons[research].visible = sim.is_research_known(research)
		_buttons[research].refresh(sim, amount)
		if _buttons[research].visible:
			_headers[research.place].visible = true
