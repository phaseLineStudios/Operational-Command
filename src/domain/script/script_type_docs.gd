class_name ScriptTypeDocs
extends RefCounted
## Turns a game object's field and method tables into docs, and checks a method call's
## argument count against them.


## Docs of [param fields] (name -> [help, returns]) and [param methods]
## (name -> [params, help, returns]).
static func from_tables(fields: Dictionary, methods: Dictionary) -> Array[ScriptDoc]:
	var out: Array[ScriptDoc] = []
	for name: String in fields:
		var row: Array = fields[name]
		var help: String = row[0]
		var returns: String = row[1]
		out.append(ScriptDoc.field(name, help, returns))
	for name: String in methods:
		var row: Array = methods[name]
		out.append(_method(name, row))
	return out


## A failure when [param name] is not in [param methods] or gets the wrong number of
## [param args]; null when the call is fine.
static func check_args(
	type: String, name: String, methods: Dictionary, args: Array
) -> ScriptValues.Failure:
	if not methods.has(name):
		return ScriptValues.fail("%s has no method '%s'" % [type, name])
	var row: Array = methods[name]
	var d := _method(name, row)
	if args.size() < d.min_args() or (d.max_args() >= 0 and args.size() > d.max_args()):
		return ScriptValues.fail("%s(%s) was given %d argument(s)" % [name, d.params, args.size()])
	return null


static func _method(name: String, row: Array) -> ScriptDoc:
	var params: String = row[0]
	var help: String = row[1]
	var returns: String = row[2]
	return ScriptDoc.new(name, params, help, returns)
