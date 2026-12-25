class_name LaterCost extends Resource
## Something that has to be built in from a certain number of a kind on. This is
## how later buildings need more kinds of things than the first ones did.

@export var resource: ResourceDef
## The first building that needs it: 3 is the third of its kind.
@export_range(1, 100, 1, "or_greater") var first_at := 3
@export var amount := 10.0
## Each further building needs this many times more.
@export_range(1.0, 10.0, 0.01) var growth := 3.0


func get_amount(owned: int) -> float:
	return 0.0 if owned + 1 < first_at else amount * pow(growth, owned + 1 - first_at)
