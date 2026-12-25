class_name Exploration extends RefCounted
## Ruins and caves: what it takes to explore them and what that gives. The land is
## shared by the whole world, so the settlement that pays is passed in.

signal explored(hex: Vector2i)

var ruins_explored_count := 0

var _map: WorldMap
var _rules: ExplorationRules
var _discoveries: Discoveries


func _init(map: WorldMap, rules: ExplorationRules, discoveries: Discoveries) -> void:
	_map = map
	_rules = rules
	_discoveries = discoveries


## Every ruin gives more than the last.
func get_ruins_reward() -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(Amounts.times(_rules.ruins_reward,
			pow(_rules.ruins_reward_growth, ruins_explored_count)))


## Someone has to go and look, so it takes a first worker.
func can_explore_ruins(hex: Vector2i, workforce: Workforce) -> bool:
	return _map.ruins.has(hex) and _map.revealed.has(hex) and workforce.count > 0


func explore_ruins(hex: Vector2i, workforce: Workforce, storage: CampStorage) -> bool:
	if not can_explore_ruins(hex, workforce):
		return false
	_map.ruins.erase(hex)
	storage.store_all(get_ruins_reward())
	ruins_explored_count += 1
	_map.reveal_around(hex, _rules.ruins_sight)
	explored.emit(hex)
	return true


func get_cave_cost() -> Dictionary[ResourceDef, float]:
	return Amounts.rounded_up(Amounts.times(_rules.cave_cost,
			pow(_rules.cave_cost_growth, _map.explored_caves.size())))


## Whether anyone knows what to look for in a cave.
func knows_caves() -> bool:
	return _discoveries.is_made(_rules.cave_discovery)


func can_explore_cave(hex: Vector2i, storage: CampStorage) -> bool:
	return knows_caves() and _map.is_unexplored_cave(hex) and storage.can_pay(get_cave_cost())


func explore_cave(hex: Vector2i, storage: CampStorage) -> bool:
	if not can_explore_cave(hex, storage):
		return false
	storage.pay(get_cave_cost())
	explore_cave_for_free(hex, storage)
	return true


## A prospector's work: no price, but it teaches as usual.
func explore_cave_for_free(hex: Vector2i, storage: CampStorage) -> void:
	if _map.deposits.has(hex) and not _map.explored_caves.has(hex):
		_map.explored_caves[hex] = true
		storage.store_all(_rules.cave_reward)
		explored.emit(hex)


## Some landmarks give something when they are found.
func get_landmark_reward(landmark: LandmarkDef) -> Dictionary[ResourceDef, float]:
	if landmark.effect != LandmarkDef.Effect.LOOKOUT:
		return {}
	return Amounts.times(_rules.lookout_reward, landmark.amount)


func to_save_data() -> Dictionary:
	return {"ruins_explored_count": ruins_explored_count}


func load_save_data(data: Dictionary) -> void:
	ruins_explored_count = int(data.ruins_explored_count)
