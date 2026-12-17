class_name UpgradeButton
extends Button
## Shows one upgrade and buys its next level when pressed.

var _upgrade: UpgradeDefinition


func setup(upgrade: UpgradeDefinition, on_bought: Callable) -> void:
	_upgrade = upgrade
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override("font_size", 13)
	pressed.connect(on_bought.bind(upgrade))


func refresh(sim: FarmSim) -> void:
	var level := sim.get_upgrade_level(_upgrade)
	var price := "done" if level >= _upgrade.max_level else "%d %s" % [
			sim.get_upgrade_cost(_upgrade), _upgrade.paid_with.product_name.to_lower()]
	text = "%s %d/%d (%s)\n%s" % [
			_upgrade.display_name, level, _upgrade.max_level, price, _upgrade.description]
	disabled = not sim.can_buy_upgrade(_upgrade)
