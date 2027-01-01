class_name Catalog extends RefCounted
## Everything in data/, found by folder. A new building, recipe or discovery is a
## new file; nothing has to be listed anywhere.

const DATA_FOLDER := "res://data"
const RULES_PATH := "res://data/rules/game_rules.tres"

var rules: GameRules
var resources: Dictionary[StringName, ResourceDef] = {}
var buildings: Dictionary[StringName, BuildingDef] = {}
var tiles: Dictionary[StringName, TileDef] = {}
var recipes: Dictionary[StringName, RecipeDef] = {}
var discoveries: Dictionary[StringName, DiscoveryDef] = {}
var research: Dictionary[StringName, ResearchDef] = {}
var landmarks: Dictionary[StringName, LandmarkDef] = {}
var travellers: Dictionary[StringName, TravellerDef] = {}
var sky_events: Dictionary[StringName, SkyEventDef] = {}
var projects: Dictionary[StringName, ProjectDef] = {}
var wonders: Dictionary[StringName, WonderDef] = {}
var regions: Dictionary[StringName, RegionDef] = {}
var specialities: Dictionary[StringName, SpecialityDef] = {}
var places: Dictionary[StringName, PlaceDef] = {}
var guards: Dictionary[StringName, GuardDef] = {}
var outposts: Dictionary[StringName, OutpostDef] = {}
var callings: Dictionary[StringName, CallingDef] = {}
var megaprojects: Dictionary[StringName, MegaprojectDef] = {}
var treasures: Dictionary[StringName, TreasureDef] = {}


static func load_all() -> Catalog:
	var catalog := Catalog.new()
	catalog.rules = load(RULES_PATH)
	catalog._load_folder(DATA_FOLDER)
	return catalog


## What can be found in caves.
func get_deposits() -> Array[ResourceDef]:
	return resources.values().filter(
			func(resource: ResourceDef) -> bool: return resource.is_deposit())


## What wagons can carry: everything but knowledge.
func get_wares() -> Array[ResourceDef]:
	return resources.values().filter(func(resource: ResourceDef) -> bool:
		return resource != rules.travellers.knowledge)


## Weapons, the best first.
func get_weapons() -> Array[ResourceDef]:
	var weapons := resources.values().filter(
			func(resource: ResourceDef) -> bool: return resource.is_weapon())
	weapons.sort_custom(func(a: ResourceDef, b: ResourceDef) -> bool:
		return a.arms_strength > b.arms_strength)
	return weapons


## What explorers wear, the best first.
func get_armour() -> Array[ResourceDef]:
	var armour := resources.values().filter(
			func(resource: ResourceDef) -> bool: return resource.is_armour())
	armour.sort_custom(func(a: ResourceDef, b: ResourceDef) -> bool:
		return a.armour_strength > b.armour_strength)
	return armour


## The building that is put on explored caves.
func get_mine() -> BuildingDef:
	for building: BuildingDef in buildings.values():
		if building.tier <= 1 and building.is_mine():
			return building
	return null


## A great project or a wonder, or null.
func get_project(id: StringName) -> ProjectDef:
	return wonders[id] if wonders.has(id) else projects.get(id)


func add(def: DataDef) -> void:
	for kind: Array in [[ResourceDef, resources], [BuildingDef, buildings], [TileDef, tiles],
			[RecipeDef, recipes], [DiscoveryDef, discoveries], [ResearchDef, research],
			[LandmarkDef, landmarks], [TravellerDef, travellers],
			[SkyEventDef, sky_events], [WonderDef, wonders], [ProjectDef, projects],
			[RegionDef, regions],
			[SpecialityDef, specialities], [PlaceDef, places],
			[GuardDef, guards], [OutpostDef, outposts], [CallingDef, callings],
			[MegaprojectDef, megaprojects], [TreasureDef, treasures]]:
		if is_instance_of(def, kind[0]):
			kind[1][def.id] = def
			# A wonder is a project too, but not one that can be started anywhere.
			return


# ResourceLoader also lists the files of an exported game, where DirAccess finds
# other names.
func _load_folder(folder: String) -> void:
	for entry in ResourceLoader.list_directory(folder):
		if entry.ends_with("/"):
			_load_folder(folder.path_join(entry.trim_suffix("/")))
		elif entry.ends_with(".tres"):
			var def := load(folder.path_join(entry)) as DataDef
			if def != null:
				add(def)
