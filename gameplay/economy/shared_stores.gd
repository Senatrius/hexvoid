class_name SharedStores extends RefCounted
## Several settlements with one stock. Each still has stores of its own, but all of them
## count together, and what one puts in, every other can use right away.

# Weak, because each of them keeps this.
var _members: Array[WeakRef] = []


## Makes one stock out of those of two settlements, and of all they share theirs with.
static func join(a: CampStorage, b: CampStorage) -> void:
	if a == b or (a.shared != null and a.shared == b.shared):
		return
	var group := a.shared
	if group == null:
		group = SharedStores.new()
		group._add(a)
	var others: Array[CampStorage] = [b]
	if b.shared != null:
		others = b.shared.get_members()
	# They all have the same stock already, so it is only added once.
	a.merge(b)
	for other in others:
		other.use_stock_of(a)
		group._add(other)


func get_members() -> Array[CampStorage]:
	var members: Array[CampStorage] = []
	for member in _members:
		if member.get_ref() != null:
			members.append(member.get_ref())
	return members


func get_capacity(resource: ResourceDef) -> float:
	var capacity := 0.0
	for member in _members:
		var storage: CampStorage = member.get_ref()
		if storage != null:
			capacity += storage.get_own_capacity(resource)
	return minf(capacity, Amounts.MOST)


## Whether this is the one that saves the stock for all of them.
func is_first(storage: CampStorage) -> bool:
	return _members[0].get_ref() == storage


func _add(storage: CampStorage) -> void:
	_members.append(weakref(storage))
	storage.shared = self
