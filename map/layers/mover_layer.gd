class_name MoverLayer extends MapLayer
## Everything that comes and goes: carriers, travellers and pieces of fallen stars.
## Drawn every frame.

const CARRIER := Color("e9dcc0")
const TRAVELLER := Color("9a78b5")
const STAR_PIECE := Color("ffefb0")
const BOAT_SIZE := 0.8


func _process(delta: float) -> void:
	forget()
	super(delta)


func _add_all() -> void:
	_add_carriers()
	_add_travellers()
	for hex in _world.sky.get_pieces_in(_settlement.region):
		add(_library.get_plain(PlaceModels.star_piece), at(hex), STAR_PIECE)


func _add_carriers() -> void:
	for building in _settlement.buildings.get_all():
		if not building.needs_carrier():
			continue
		var along := _settlement.carriers.get_progress(building.position)
		var hexes := _settlement.carriers.get_way(building.position).hexes
		if along < 0.0 or hexes.size() < 2:
			continue
		var steps := (hexes.size() - 1) * along
		var step := mini(floori(steps), hexes.size() - 2)
		var from := get_center(hexes[step])
		var to := get_center(hexes[step + 1])
		var place := from.lerp(to, steps - step)
		if _map.is_open_water(HexMath.from_pixel(Vector2(place.x, place.z), 1.0)):
			if _settlement.ways.has_boats():
				add(_library.get_plain(WorldModels.boat), Transform3D(Basis(Vector3.UP,
						get_turn(hexes[step], hexes[step + 1])).scaled(Vector3.ONE * BOAT_SIZE),
						place))
			# Up to the waist, unless there is a bridge.
			elif not _settlement.ways.has_bridges():
				place.y = -0.25
		add(_library.get_plain(PlaceModels.person), Transform3D(Basis.IDENTITY, place), CARRIER)


# Next to the markets and the grand bazaar, as many as there are stalls.
func _add_travellers() -> void:
	var left := _world.visits.get_visits_in(_settlement.region).size()
	for building in _settlement.buildings.get_all():
		for stall in mini(building.definition.stalls, left):
			left -= 1
			_add_traveller(building.position, stall)
	for site in _world.projects.get_sites_in(_settlement.region):
		if TravellerVisits.has_stalls(site):
			for stall in left:
				_add_traveller(site.position, stall)


func _add_traveller(market: Vector2i, stall: int) -> void:
	add(_library.get_plain(PlaceModels.person), Transform3D(Basis.from_scale(
			Vector3.ONE * 1.3), get_center(market) + Vector3(0.05 + 0.3 * stall, 0.0, 0.68)),
			TRAVELLER)
