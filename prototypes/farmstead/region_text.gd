class_name RegionText extends RefCounted
## What is known about a region of the world, for the player.

const SOIL_NAMES: Dictionary[TerrainMap.Soil, String] = {
	TerrainMap.Soil.POOR: "mostly poor",
	TerrainMap.Soil.NORMAL: "mostly normal",
	TerrainMap.Soil.RICH: "mostly rich",
	TerrainMap.Soil.FROZEN: "mostly frozen",
}


## Shorter with [param is_settled]: whoever lives there knows what the land is like.
## [param is_restored] is for the wonder there, if any.
static func describe(region: WorldRegion, is_settled := false, is_restored := false) -> String:
	if region.hex == World.HOME:
		return "Where it all began."
	var lines := PackedStringArray()
	if not region.display_name.is_empty():
		lines.append(region.kind.display_name)
	if not is_settled:
		lines.append(region.kind.description + ".")
	if region.kind.is_sea():
		return "\n".join(lines)
	if (region.has_finds() or region.get_delve() != null) and not region.is_scouted:
		lines.append("Something is there. Explorers could find out what it is.")
	if region.wonder != null and not region.is_scouted:
		lines.append("Something great stands there. Scouts could find out what it is.")
	if not region.is_scouted:
		lines.append("Nobody has been there yet.")
		return "\n".join(lines)
	lines.append("Soil: " + SOIL_NAMES[region.soil])
	lines.append("Water: " + ("a river" if region.has_river else "hardly any"))
	var ores := PackedStringArray()
	for ore in region.ores:
		ores.append(CostText.resource_name(ore))
	lines.append("Mountains: " + ("nothing worth digging for" if ores.is_empty()
			else ", ".join(ores)))
	if region.speciality != null:
		lines.append("%s: %s" % [region.speciality.display_name,
				region.speciality.description.to_lower()])
	if region.place != null and not is_settled:
		lines.append(_describe_place(region))
	if region.wonder != null:
		lines.append("%s: %s. %s" % [region.wonder.display_name, region.wonder.description,
				"It is restored" if is_restored
				else "It lies in ruins, but whoever lives there can restore it"])
	return "\n".join(lines)


## What people there live from, or could live from once somebody settles.
static func describe_callings(world: World, region: WorldRegion) -> String:
	if not region.is_scouted or not world.expeditions.is_known():
		return ""
	var calling := world.callings.get_calling(region.hex)
	if calling != null:
		return "\nCalling: %s" % calling.display_name.to_lower()
	# What suits any land says nothing about this one.
	var names := world.callings.get_choices(region.hex).filter(
			func(choice: CallingDef) -> bool: return not choice.regions.is_empty()).map(
			func(choice: CallingDef) -> String: return choice.display_name.to_lower())
	return "" if names.is_empty() else "\nGood land for %s" % " or ".join(names)


static func _describe_place(region: WorldRegion) -> String:
	if region.get_delve() != null:
		return "%s: %s" % [region.place.display_name, region.place.description]
	if not region.has_finds():
		return region.place.display_name + ". Nothing is left there."
	var text := "%s: %s" % [region.place.display_name, region.place.description]
	if region.guard != null:
		text += ". Guarded by %s, strength %d" % [
				region.guard.display_name.to_lower(), roundi(region.guard_strength)]
	return text + ("." if region.place_left >= 1.0 else ". %s%% of it is still there."
			% CostText.percent(snappedf(region.place_left, 0.01)))


## "2 h 30 min", "45 min" or "less than a minute".
static func duration(seconds: float) -> String:
	var minutes := ceili(seconds / 60.0)
	if seconds < 60.0:
		return "less than a minute"
	if minutes < 60:
		return "%d min" % minutes
	return ("%d h %d min" % [floori(minutes / 60.0), minutes % 60]).trim_suffix(" 0 min")
