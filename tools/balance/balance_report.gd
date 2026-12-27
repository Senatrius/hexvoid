class_name BalanceReport extends RefCounted
## Writes down what a simulated player got, when, and what share of a full store that
## took. Prints the state of the settlement now and then.

const STATE_MINUTES: Array[int] = [5, 10, 20, 30, 45, 60, 90, 120]

var hours := 0.0
var played := 0.0
## For tests, which only care about the result.
var is_quiet := false

var _world: World
var _counts: Dictionary[String, int] = {}
var _next_state := 0
# Gone by the time a fight is over.
var _guard_strength := 0.0


func _init(world: World) -> void:
	_world = world


func note_time(now: float, now_played: float) -> void:
	hours = now
	played = now_played
	if _next_state < STATE_MINUTES.size() and hours * 60.0 >= STATE_MINUTES[_next_state]:
		_next_state += 1
		print_state("playing")


func note_purchase(wish: Wish) -> void:
	_counts[wish.id] = _counts.get(wish.id, 0) + 1
	# Everyday purchases are only counted.
	if wish.id in ["worker", "field"] or wish.id.begins_with("upgrade") \
			or (wish.id.begins_with("research") and _counts[wish.id] > 1):
		return
	var parts := PackedStringArray()
	for resource in wish.cost:
		parts.append("%s %d (%d%%)" % [resource.id, wish.cost[resource],
				roundi(100.0 * wish.cost[resource]
						/ maxf(_world.current.storage.get_capacity(resource), 1.0))])
	_say("  %s  %s %d: %s" % [_get_time(), wish.id, _counts[wish.id], ", ".join(parts)])


func note_project(site: ProjectSite) -> void:
	_say("  %s  %s 1: finished" % [_get_time(), site.definition.id])


func note_scouts(region: WorldRegion, count: int) -> void:
	_say("  %s  scouts back from %s, %d more regions known" % [
			_get_time(), region.kind.id, count])


func note_outposts() -> void:
	_say("  %s  outposts: %d" % [_get_time(), _world.outposts.get_built().size()])


func note_settlers(settlement: Settlement, _is_new: bool) -> void:
	_say("  %s  %d settlers arrived" % [_get_time(), settlement.workforce.count])


func note_guards(region: WorldRegion) -> void:
	_guard_strength = region.guard_strength


func note_fight(region: WorldRegion, is_won: bool) -> void:
	_say("  %s  explorers %s, strength %d, %d from home" % [_get_time(),
			"won" if is_won else "lost", roundi(_guard_strength),
			HexMath.distance(region.hex, World.HOME)])


func note_finds(finds: Explorers.Finds) -> void:
	var parts := PackedStringArray()
	for relic in finds.relics:
		parts.append("RELIC %s" % relic.id)
	for resource in finds.goods:
		parts.append("%s %d" % [resource.id, finds.goods[resource]])
	_say("  %s  explorers back: %s" % [_get_time(), ", ".join(parts)])


func note_break(hours_away: float) -> void:
	_say("  %s  away for %.1f h" % [_get_time(), hours_away])


func print_state(label: String) -> void:
	var settlement := _world.current
	var income := Income.new(settlement)
	var stocks := PackedStringArray()
	for resource: ResourceDef in _world.catalog.resources.values():
		if settlement.storage.known.has(resource.id):
			stocks.append("%s %d/%d %+.1f" % [resource.id,
					settlement.storage.get_amount(resource.id),
					settlement.storage.get_capacity(resource),
					income.per_minute.get(resource, 0.0)])
	_say("= %s %s: %d/%d workers, %d buildings, %d fields, speed %d%%, %d of %d hexes seen" % [
			_get_time(), label, settlement.workforce.count, settlement.workforce.get_housing(),
			settlement.buildings.get_all().size(), settlement.land.count_planted(),
			roundi(settlement.upkeep.get_settlement_speed() * 100.0),
			_world.current.map.revealed.size(), _world.current.map.terrain.soil.size()])
	_say("    " + ", ".join(stocks))


func print_summary() -> void:
	print("Bought: ", _counts)


func _get_time() -> String:
	return "%s (%s played)" % [_to_clock(hours), _to_clock(played)]


static func _to_clock(time: float) -> String:
	var minutes := floori(time * 60.0)
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


func _say(line: String) -> void:
	if not is_quiet:
		print(line)
