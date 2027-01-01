class_name RouteRow extends VBoxContainer
## One trade route: what goes where, what it is doing, how many wagons it has and how
## full it keeps the stores there. The player changes the last two here.

signal wagon_added
signal wagon_removed
signal closed
signal fill_picked(share: float)

const SHARES: Array[float] = [0.25, 0.5, 0.75, 1.0]
const STATUS_TEXTS: Dictionary[TradeRoutes.Status, String] = {
	TradeRoutes.Status.GOING: "On the way there",
	TradeRoutes.Status.RETURNING: "Coming back",
	TradeRoutes.Status.NO_WAGONS: "Needs a wagon",
	TradeRoutes.Status.NO_WAY: "No way there",
	TradeRoutes.Status.FULL: "Enough is there",
	TradeRoutes.Status.SHORT: "Too little to spare",
	TradeRoutes.Status.SHARED: "Not needed: both use the same stores now",
}

var close_button := Button.new()
var fill_choice := OptionButton.new()
var wagons_row := StepperRow.new()

var _title := Label.new()
var _status := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	close_button.text = "End"
	close_button.tooltip_text = "Ends this route. Its wagons are free again."
	close_button.pressed.connect(closed.emit)
	top.add_child(_title)
	top.add_child(close_button)
	add_child(top)
	_status.add_theme_font_size_override("font_size", 13)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	wagons_row.added.connect(wagon_added.emit)
	wagons_row.removed.connect(wagon_removed.emit)
	add_child(wagons_row)
	for share in SHARES:
		fill_choice.add_item("Keep the stores there %s%% full" % CostText.percent(share))
	fill_choice.item_selected.connect(func(index: int) -> void: fill_picked.emit(SHARES[index]))
	add_child(fill_choice)
	add_child(HSeparator.new())
	for button: Button in [close_button, fill_choice]:
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 14)


func refresh(world: World, route: TradeRoute) -> void:
	var trade := world.trade
	_title.text = "%s: %s to %s" % [route.resource.display_name,
			world.get_settlement_name(world.get_settlement(route.from)),
			world.get_settlement_name(world.get_settlement(route.to))]
	_status.text = STATUS_TEXTS[trade.get_status(route, world)]
	if route.journey != null:
		if not route.is_returning:
			_status.text += " with %s" % CostText.amount(route.cargo)
		_status.text += ", %s left" % RegionText.duration(route.journey.seconds_left)
	if route.wagons > 0:
		_status.text += ". Up to %s per minute" \
				% CostText.amount(trade.get_most_per_minute(route))
	wagons_row.show_state("Wagons", route.wagons > 0, trade.get_free_wagons() > 0
			or route.wagons < route.wagons_out, str(route.wagons))
	fill_choice.selected = SHARES.find(route.fill_share)
