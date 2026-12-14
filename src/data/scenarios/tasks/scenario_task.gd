class_name ScenarioTask
extends Resource
## One step in a placed unit's scripted plan (move, defend, wait, ...).
##
## Tasks form a chain per unit through [member prev_index]/[member next_index],
## which are indices into [member ScenarioData.tasks]. Subclasses add their own
## parameters by overriding [method type_name], [method _params_to_dict] and
## [method _read_params].

## Unique id within the scenario.
@export var id: String = ""
## Index into [member ScenarioData.units] of the unit that runs this task.
@export var unit_index: int = -1
## Where the task happens, in map metres.
@export var position_m: Vector2 = Vector2.ZERO
## Previous task in the unit's chain; -1 when this is the first.
@export var prev_index: int = -1
## Next task in the unit's chain; -1 when this is the last.
@export var next_index: int = -1

## The file's data when its type is unknown to this build; written back unchanged.
## Such a task keeps its list position, so indices into the list stay valid; the
## task runner skips it.
var unknown_data: Dictionary = {}


## Name used in files, e.g. "move". Every subclass overrides this.
func type_name() -> String:
	return ""


func to_dict() -> Dictionary:
	if not unknown_data.is_empty():
		return unknown_data.duplicate(true)
	var d := {
		"type": type_name(),
		"id": id,
		"unit_index": unit_index,
		"position_m": DictReader.vec2_to_dict(position_m),
		"prev_index": prev_index,
		"next_index": next_index,
	}
	d.merge(_params_to_dict())
	return d


## The task subclass for a file's "type". An unknown type gives a plain [ScenarioTask]
## holding [member unknown_data], and an issue is recorded.
static func from_dict(r: DictReader) -> ScenarioTask:
	var type := r.string("type")
	var task := create(type)
	if task == null:
		r.issues.append("task %s: unknown type '%s'" % [r.string("id"), type])
		task = ScenarioTask.new()
		task.unknown_data = r.to_dict()
	task.id = r.string("id")
	task.unit_index = r.integer("unit_index", -1)
	task.position_m = r.vec2("position_m")
	task.prev_index = r.integer("prev_index", -1)
	task.next_index = r.integer("next_index", -1)
	task._read_params(r)
	return task


## Every task type name, in editor menu order.
static func type_names() -> Array[String]:
	return ["move", "defend", "patrol", "wait", "set_behaviour", "set_combat_mode"]


## Subclass parameters for [method to_dict].
func _params_to_dict() -> Dictionary:
	return {}


## Read subclass parameters written by [method _params_to_dict].
func _read_params(_r: DictReader) -> void:
	pass


## A new task of [param type] (e.g. "move"); null for an unknown type.
static func create(type: String) -> ScenarioTask:
	match type:
		"move":
			return MoveTask.new()
		"defend":
			return DefendTask.new()
		"patrol":
			return PatrolTask.new()
		"wait":
			return WaitTask.new()
		"set_behaviour":
			return SetBehaviourTask.new()
		"set_combat_mode":
			return SetCombatModeTask.new()
	return null
