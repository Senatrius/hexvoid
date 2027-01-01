class_name DelveSite extends RefCounted
## How far people have come in one delve.

## The last floor whose guardian has been beaten.
var deepest := 0
## Each is behind a guardian. Parties start from the last one.
var camps := 0
## How strong the next guardian still is. Those who lost to them weakened them.
var guardian_left := 1.0
## How much of the next treasure has been found.
var find_progress := 0.0


func to_save_data() -> Dictionary:
	return {"deepest": deepest, "camps": camps, "guardian_left": guardian_left,
			"find_progress": find_progress}


static func from_save_data(data: Dictionary) -> DelveSite:
	var site := DelveSite.new()
	site.deepest = int(data.deepest)
	site.camps = int(data.camps)
	site.guardian_left = data.guardian_left
	site.find_progress = data.find_progress
	return site
