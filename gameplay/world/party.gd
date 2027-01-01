class_name Party extends RefCounted
## People who leave a settlement together, with the best weapons and armour there are,
## and may have to fight. [Explorers] travel the world, [Delves] go below it.

## How many are out. 0 while nobody is.
var count := 0
## Weapons they carry and armour they wear. They bring them back.
var arms: Dictionary[ResourceDef, float] = {}
## From 1.0 down. Hurt people are weaker.
var health := 1.0
## Null unless they are in one.
var fight: Fight
## They stand before somebody they may not beat, and wait for the player to decide.
var is_waiting := false

var _modifiers: Modifiers
# Weapons, then armour. Everyone takes one of each, the best first.
var _gear: Array[Array] = []


func is_out() -> bool:
	return count > 0


## The best weapons and armour there are for so many people.
func pick_arms(people: int, storage: CampStorage) -> Dictionary[ResourceDef, float]:
	var picked: Dictionary[ResourceDef, float] = {}
	for kind: Array[ResourceDef] in _gear:
		var without := float(people)
		for item in kind:
			var taken := minf(without, floorf(storage.get_amount(item.id)))
			if taken > 0.0:
				picked[item] = taken
				without -= taken
	return picked


## Compared to one unarmed explorer.
func get_strength(people: int, with_arms: Dictionary[ResourceDef, float]) -> float:
	var strength := float(people)
	for item in with_arms:
		var gain := item.armour_strength if item.is_armour() else item.arms_strength - 1.0
		strength += with_arms[item] * gain
	return strength * _modifiers.get_factor(ModifierDef.Stat.STRENGTH)


## Of those who are out, as they are now.
func get_party_strength() -> float:
	return get_strength(count, arms) * health


## Who they are fighting or waiting for, or null.
func get_opponent() -> GuardDef:
	return null


func get_opponent_strength() -> float:
	return 0.0


## Whether a fight is worth showing to the player.
func needs_watching() -> bool:
	return true


## Fights those they are waiting for, however it may end.
func attack() -> void:
	pass


func go_home() -> void:
	pass
