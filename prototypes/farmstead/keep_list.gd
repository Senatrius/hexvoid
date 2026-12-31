class_name KeepList extends VBoxContainer
## How much of its ingredients a workshop has to leave at the camp. Counts for every
## workshop of the settlement, but this is where the player notices.

signal changed(resource: ResourceDef, share: float)

const TOOLTIP := "For building and discoveries, for example. Upkeep can still use it, " \
		+ "and what is sent straight to a workshop doesn't count"

var _title := Label.new()
var _rows: Array[StepperRow] = []
# What the rows show.
var _shown: Array[ResourceDef] = []
var _reserves: Reserves


func _init() -> void:
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.text = "All workshops here leave you at least:"
	_title.tooltip_text = TOOLTIP
	_title.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_title)


## [param building] may be null.
func refresh(settlement: Settlement, building: BuildingInstance) -> void:
	_shown.clear()
	if building != null:
		_shown.assign(settlement.goods.get_ingredients(building))
	visible = not _shown.is_empty()
	_reserves = settlement.reserves
	while _rows.size() < _shown.size():
		_add_row(_rows.size())
	for i in _rows.size():
		_rows[i].visible = i < _shown.size()
		if _rows[i].visible:
			_show_resource(_rows[i], _shown[i])


func _show_resource(row: StepperRow, resource: ResourceDef) -> void:
	var share := _reserves.get_share(resource)
	var amount := "nothing" if share <= 0.0 else "%s (%s%%)" % [
			CostText.amount(_reserves.get_kept(resource)), CostText.percent(share)]
	row.show_state("%s: %s" % [resource.display_name, amount],
			share > 0.0, share < Reserves.MOST - 0.001)


func _add_row(index: int) -> void:
	var row := StepperRow.new()
	row.added.connect(_change.bind(index, Reserves.STEP))
	row.removed.connect(_change.bind(index, -Reserves.STEP))
	add_child(row)
	_rows.append(row)


func _change(index: int, difference: float) -> void:
	changed.emit(_shown[index], _reserves.get_share(_shown[index]) + difference)
