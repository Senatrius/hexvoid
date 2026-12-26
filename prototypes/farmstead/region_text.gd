class_name RegionText extends RefCounted
## What is known about a region of the world, for the player.

const SOIL_NAMES: Dictionary[TerrainMap.Soil, String] = {
	TerrainMap.Soil.POOR: "mostly poor",
	TerrainMap.Soil.NORMAL: "mostly normal",
	TerrainMap.Soil.RICH: "mostly rich",
	TerrainMap.Soil.FROZEN: "mostly frozen",
}


## Shorter with [param is_settled]: whoever lives there knows what the land is like.
static func describe(region: WorldRegion, is_settled := false) -> String:
	if region.hex == World.HOME:
		return "Where it all began."
	var lines := PackedStringArray()
	if not region.display_name.is_empty():
		lines.append(region.kind.display_name)
	if not is_settled:
		lines.append(region.kind.description + ".")
	if region.kind.is_sea():
		return "\n".join(lines)
	if not region.is_scouted:
		lines.append("")
		lines.append("Nobody has been there yet. Scouts can find out about its soil, its water, "
				+ "what lies in its mountains and what it is best at.")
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
	return "\n".join(lines)


## "2 h 30 min", "45 min" or "less than a minute".
static func duration(seconds: float) -> String:
	var minutes := ceili(seconds / 60.0)
	if seconds < 60.0:
		return "less than a minute"
	if minutes < 60:
		return "%d min" % minutes
	return ("%d h %d min" % [floori(minutes / 60.0), minutes % 60]).trim_suffix(" 0 min")
