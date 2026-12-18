class_name ScriptObjective
extends ScriptObject
## A briefing objective as scripts see it: objective("bridge").complete(), .state, ...

## Fields: name -> [help, returns].
const FIELDS: Dictionary[String, Array] = {
	"id": ["The objective's id in the briefing.", "text"],
	"title": ["Its text in the briefing.", "text"],
	"state": ['"pending", "completed" or "failed".', "text"],
}
## Methods: name -> [params, help, returns].
const METHODS: Dictionary[String, Array] = {
	"complete": ["", "Mark it completed.", ""],
	"fail": ["", "Mark it failed.", ""],
	"reset": ["", "Mark it pending again.", ""],
}
const STATES: Array[String] = ["pending", "completed", "failed"]

var id: String
var _system_ref: WeakRef


func _init(p_id: String, system: TriggerSystem) -> void:
	id = p_id
	_system_ref = weakref(system)


## Put the type's docs in [param host].
static func document(host: ScriptHost) -> void:
	host.types["Objective"] = ScriptTypeDocs.from_tables(FIELDS, METHODS)


func type_name() -> String:
	return "Objective"


func text() -> String:
	return id


func field(name: String) -> Variant:
	var s: TriggerSystem = _system_ref.get_ref()
	match name:
		"id":
			return id
		"title":
			return s.objectives.title(id)
		"state":
			return STATES[s.objectives.state(id)]
	return super.field(name)


func method(run: ScriptRun, name: String, args: Array) -> Variant:
	var bad := ScriptTypeDocs.check_args("Objective", name, METHODS, args)
	if bad:
		return bad
	var s: TriggerSystem = _system_ref.get_ref()
	match name:
		"complete":
			s.objectives.set_state(id, MissionObjectives.State.SUCCESS)
		"fail":
			s.objectives.set_state(id, MissionObjectives.State.FAILED)
		"reset":
			s.objectives.set_state(id, MissionObjectives.State.PENDING)
		_:
			return super.method(run, name, args)
	return null
