class_name WallLayer extends MapLayer
## A wall around the town once it is large enough, so its edge is easy to see:
## first logs, later stone. Mountains are as good as a wall. Only for the looks;
## carriers have a gate wherever a road leads out.

func _watch() -> void:
	_connections.add(_settlement.buildings.changed, forget)
	_connections.add(_settlement.roads.changed, forget)


func _add_all() -> void:
	var town := _settlement.buildings.get_town()
	if town.size() < _style.palisade_from:
		return
	var is_stone := town.size() >= _style.stone_wall_from
	var wall := _library.get_plain(WallModels.stone_wall if is_stone else WallModels.palisade)
	var gate := _library.get_plain(
			WallModels.stone_gate if is_stone else WallModels.palisade_gate)
	for side in HexOutline.get_sides(town, _map.terrain.mountains):
		var is_gate := _settlement.roads.steps.has(Traffic.get_step(side[0], side[1]))
		add(gate if is_gate else wall, at(side[0], get_turn(side[0], side[1])))
