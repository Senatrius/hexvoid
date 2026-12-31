class_name Reserves extends RefCounted
## What workshops have to leave at the camp: what upkeep needs soon, and what the player
## wants to keep for something else. Only workshops care. Upkeep, building and everything
## else the player pays for can use it all.

## One press more or less.
const STEP := 0.1
## With everything kept, nothing would ever be made.
const MOST := 0.9

var _storage: CampStorage
var _upkeep: Upkeep
# As shares of what the camp can hold, so they grow along with it.
var _kept: Dictionary[ResourceDef, float] = {}


func _init(storage: CampStorage, upkeep: Upkeep) -> void:
	_storage = storage
	_upkeep = upkeep


## A new dictionary each time.
func get_all() -> Dictionary[ResourceDef, float]:
	var all := _upkeep.get_reserve()
	for resource in _kept:
		all[resource] = maxf(all.get(resource, 0.0), get_kept(resource))
	return all


## How much the player keeps.
func get_kept(resource: ResourceDef) -> float:
	return get_share(resource) * _storage.get_capacity(resource)


## The same as a share of what the camp can hold.
func get_share(resource: ResourceDef) -> float:
	return _kept.get(resource, 0.0)


## Returns false if it is that much already.
func set_share(resource: ResourceDef, share: float) -> bool:
	var new_share := clampf(snappedf(share, STEP), 0.0, MOST)
	if is_equal_approx(new_share, get_share(resource)):
		return false
	if new_share > 0.0:
		_kept[resource] = new_share
	else:
		_kept.erase(resource)
	return true


func to_save_data() -> Dictionary:
	return Amounts.to_save_data(_kept)


func load_save_data(data: Dictionary, catalog: Catalog) -> void:
	_kept = Amounts.from_save_data(data, catalog)
