class_name UpgradeOverview
extends VBoxContainer
## Every known upgrade at a glance, grouped by the building it improves.

const PLACE_NAMES: Dictionary[UpgradeDefinition.Place, String] = {
	UpgradeDefinition.Place.FARMSTEADS: "Farmsteads",
	UpgradeDefinition.Place.LUMBER_CAMPS: "Lumber camps",
	UpgradeDefinition.Place.MINES: "Mines",
	UpgradeDefinition.Place.HOMES: "Homes",
	UpgradeDefinition.Place.CRAFT_BUILDINGS: "Craft buildings",
}

var _headers: Dictionary[UpgradeDefinition.Place, Label] = {}
var _buttons: Dictionary[UpgradeDefinition, UpgradeButton] = {}


func setup(upgrades: Array[UpgradeDefinition], on_bought: Callable) -> void:
	for place in PLACE_NAMES:
		var header := Label.new()
		header.text = PLACE_NAMES[place]
		add_child(header)
		_headers[place] = header
		for upgrade in upgrades:
			if upgrade.place == place:
				var button := UpgradeButton.new()
				button.setup(upgrade, on_bought)
				add_child(button)
				_buttons[upgrade] = button


func refresh(sim: FarmSim) -> void:
	for place in _headers:
		_headers[place].visible = false
	for upgrade in _buttons:
		_buttons[upgrade].visible = sim.is_upgrade_known(upgrade)
		_buttons[upgrade].refresh(sim)
		if _buttons[upgrade].visible:
			_headers[upgrade.place].visible = true
