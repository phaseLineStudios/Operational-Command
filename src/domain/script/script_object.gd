class_name ScriptObject
extends RefCounted
## A game object scripts can hold (a unit, an objective, Math, ...): fields read with a dot,
## methods called with a dot. Subclasses answer [method field] and [method method]; their
## docs go under [method type_name] in [member ScriptHost.types].


## The type's name in the docs, e.g. "Unit".
func type_name() -> String:
	return "Object"


## The field [param name]; a [ScriptValues.Failure] when there is none.
func field(name: String) -> Variant:
	return ScriptValues.fail("%s has no field '%s'" % [type_name(), name])


## Set the field [param name]; a [ScriptValues.Failure] when it cannot be set.
func set_field(name: String, _value: Variant) -> Variant:
	return ScriptValues.fail("%s.%s cannot be changed" % [type_name(), name])


## Call the method [param name] for [param run]; a [ScriptValues.Failure] when there is none.
func method(_run: ScriptRun, name: String, _args: Array) -> Variant:
	return ScriptValues.fail("%s has no method '%s'" % [type_name(), name])


## How it prints, e.g. "Unit ALPHA".
func text() -> String:
	return type_name()
