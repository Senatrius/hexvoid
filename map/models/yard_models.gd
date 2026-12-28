class_name YardModels
## What stands around the buildings of the town, put together from [PropModels]. The
## building itself is at the back of its hex, see [constant BUILDING], so there is
## room in front and on both sides.

## Where buildings with a yard stand, and how large they are.
const BUILDING := Transform3D(Basis(Vector3(0.78, 0, 0), Vector3(0, 0.88, 0), Vector3(0, 0, 0.78)),
		Vector3(-0.06, 0, -0.24))
## Where things can stand, and which way they are turned.
const SPOTS: Dictionary[Vector3, float] = {
	Vector3(-0.46, 0, 0.32): 0.3,
	Vector3(0.44, 0, 0.3): -0.35,
	Vector3(0.67, 0, -0.14): 1.4,
	Vector3(0.16, 0, 0.62): 0.0,
	Vector3(-0.22, 0, 0.6): 0.15,
}
## Spots left empty in each yard, so there is somewhere for the eye to rest.
const EMPTY_SPOTS := 1


static func has(building: StringName) -> bool:
	return not _get_props(building).is_empty()


## A yard for a building. The same [param variant] always gives the same one.
static func build(building: StringName, variant: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = hash(building) + variant
	var props := _shuffled(_get_props(building), random)
	var spots := _shuffled(SPOTS.keys(), random)
	var model := LowPoly.new()
	for i in mini(spots.size() - EMPTY_SPOTS, props.size()):
		var prop: Callable = props[i]
		prop.call(model, spots[i], SPOTS[spots[i]] + random.randf_range(-0.2, 0.2))
	return model.build()


# What can be around a building, none for those that bring what belongs to them.
static func _get_props(building: StringName) -> Array[Callable]:
	match building:
		&"hut", &"house", &"manor", &"residence":
			return [PropModels.vegetables, PropModels.washing_line, PropModels.tree,
					PropModels.bush, PropModels.fence, PropModels.firewood, PropModels.well]
		&"storehouse", &"inn":
			return [PropModels.crates, PropModels.barrels, PropModels.sacks, PropModels.cart,
					PropModels.shed, PropModels.tree]
		&"library", &"university", &"academy", &"observatory":
			return [PropModels.tree, PropModels.tree, PropModels.hedge, PropModels.hedge,
					PropModels.bush, PropModels.statue]
		&"farmstead", &"estate", &"seed_house", &"nursery", &"mill", &"windmill":
			return [PropModels.hay, PropModels.hay, PropModels.cart, PropModels.fence,
					PropModels.sacks, PropModels.tree]
		&"center", &"camp", &"camp_tools", &"camp_fire", &"camp_shelters", &"market", \
				&"hunting_cabin", &"ranch", &"stables", &"fishing_hut", &"lumber_yard", \
				&"foresters_lodge", &"mines", &"deep_mine", &"quarry", &"great_quarry", \
				&"sand_pit", &"watchtower", &"lighthouse", &"star_circle", &"furnace_vent", \
				&"channel":
			return []
	return [PropModels.crates, PropModels.barrels, PropModels.firewood, PropModels.cart,
			PropModels.shed, PropModels.sacks, PropModels.tree]


static func _shuffled(items: Array, random: RandomNumberGenerator) -> Array:
	var result := items.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var other := random.randi_range(0, i)
		var item: Variant = result[i]
		result[i] = result[other]
		result[other] = item
	return result
