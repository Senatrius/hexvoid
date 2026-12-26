class_name Visit extends RefCounted
## A traveller at the market now, and what they offer.

var definition: TravellerDef
var person := ""
var seconds_left := 0.0
var wants: Dictionary[ResourceDef, float] = {}
var gives: Dictionary[ResourceDef, float] = {}
var joins_as_worker := false
## For a guide: the hidden hex shown, or NOWHERE.
var reveal_hex := WorldMap.NOWHERE
## For a prospector: the cave explored, or NOWHERE.
var cave_hex := WorldMap.NOWHERE
## For a blessing: how much faster workers work, and for how long.
var blessing := 0.0
var blessing_seconds := 0.0
