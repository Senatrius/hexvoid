class_name OutpostBox extends VBoxContainer
## Builds an outpost in the picked region, or tells how the one there is doing.

signal built(region: WorldRegion)
signal improved(outpost: Outpost)
## Everything it gathers should come to the settlement on screen.
signal redirected(outpost: Outpost)

const OBSTACLE_TEXTS: Dictionary[Outposts.Obstacle, String] = {
	Outposts.Obstacle.UNKNOWN_LAND: "Nobody has been there yet. Scouts have to go first.",
	Outposts.Obstacle.NOTHING_TO_GATHER: "This land has nothing that is worth an outpost.",
	Outposts.Obstacle.TAKEN: "People live here already.",
	Outposts.Obstacle.GUARDED: "Somebody guards this land. Explorers have to drive them away first.",
	Outposts.Obstacle.NO_WAY: "There is no way there.",
	Outposts.Obstacle.NOT_LEARNT: "This land holds something, but nobody at home knows yet what "
			+ "to do with it.",
}

var action_button := Button.new()
var redirect_button := Button.new()

var _region: WorldRegion
var _outpost: Outpost
var _about := Label.new()
var _overview := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 8)
	for label: Label in [_about, _overview]:
		label.add_theme_font_size_override("font_size", 14)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for button: Button in [action_button, redirect_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	redirect_button.pressed.connect(func() -> void: redirected.emit(_outpost))
	action_button.pressed.connect(func() -> void:
		if _outpost == null:
			built.emit(_region)
		else:
			improved.emit(_outpost))
	for control: Control in [_about, action_button, redirect_button, _overview]:
		add_child(control)


## [param region] is the picked one, or null.
func refresh(world: World, region: WorldRegion) -> void:
	_region = region
	_outpost = null if region == null else world.outposts.get_at(region.hex)
	if region == null:
		_about.text = "Outposts send home what can't be made there, and explorers rest in " \
				+ "them. Pick a region to see what one could gather."
		action_button.visible = false
	elif _outpost != null:
		_refresh_outpost(world)
	else:
		_refresh_plan(world)
	redirect_button.visible = _outpost != null \
			and world.outposts.can_redirect(_outpost, world.current.region)
	_overview.text = _describe_all(world)


func _refresh_plan(world: World) -> void:
	var obstacle := world.outposts.get_obstacle(_region, world)
	action_button.visible = obstacle == Outposts.Obstacle.NONE
	if obstacle != Outposts.Obstacle.NONE:
		_about.text = OBSTACLE_TEXTS[obstacle]
		return
	var definition := world.outposts.get_kind(_region)
	var idle := world.current.workforce.get_idle_count()
	_about.text = ("%s. From here about %s %s a minute would arrive at home; the nearer, " \
			+ "the more.\n\n%d idle workers go to live there for good. You have %d.") % [
			definition.description,
			CostText.amount(world.outposts.get_expected_per_minute(_region, world.current.region)),
			CostText.resource_name(definition.gathers), definition.workers, idle]
	action_button.text = "Build a %s for %s" % [definition.display_name.to_lower(),
			CostText.cost(world.outposts.get_cost(definition))]
	action_button.disabled = not world.outposts.can_build(_region, world)


func _refresh_outpost(world: World) -> void:
	var outposts := world.outposts
	action_button.visible = _outpost.is_built
	if not _outpost.is_built:
		_about.text = "The builders get there in %s, also while the game is closed." \
				% RegionText.duration(_outpost.journey.seconds_left)
		return
	var goods := CostText.resource_name(_outpost.definition.gathers)
	_about.text = "%s, level %d. Gathers %s %s a minute; about %s of them arrive at " \
			% [_outpost.definition.display_name, _outpost.level + 1,
			CostText.amount(outposts.get_gathered_per_minute(_outpost)), goods,
			CostText.amount(outposts.get_delivered_per_minute(_outpost))] \
			+ "%s.\n\nWaiting there: %s. %s" % [
			world.get_settlement_name(world.get_settlement(_outpost.home)),
			CostText.amount(_outpost.waiting), _describe_wagon()]
	redirect_button.text = "Send everything to %s from now on" \
			% world.get_settlement_name(world.current)
	var rules := world.catalog.rules.outposts
	action_button.text = "Improve it: %s%% more, for %s\nLevel %d: another %s%%" % [
			CostText.percent(rules.improve_share), CostText.cost(outposts.get_improve_cost(_outpost)),
			rules.get_next_milestone(_outpost.level) + 1, CostText.percent(rules.share_per_milestone)]
	action_button.disabled = not outposts.can_improve(_outpost, world.current.storage)


func _describe_wagon() -> String:
	if _outpost.journey == null:
		return "The wagon waits for enough to be worth the trip."
	if _outpost.is_homeward:
		return "The wagon brings %s home in %s." % [CostText.amount(_outpost.cargo),
				RegionText.duration(_outpost.journey.seconds_left)]
	return "The wagon is on its way back."


static func _describe_all(world: World) -> String:
	if world.outposts.all.is_empty():
		return ""
	var arriving: Dictionary[ResourceDef, float] = {}
	for outpost in world.outposts.get_built():
		Amounts.add(arriving, outpost.definition.gathers,
				world.outposts.get_delivered_per_minute(outpost))
	return "All your outposts together: %s." % CostText.per_minute(arriving)
