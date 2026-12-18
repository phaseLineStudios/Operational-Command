class_name ScriptLists
extends RefCounted
## The methods of lists and text, and their docs.

## List methods: name -> [params, help, returns].
const LIST_METHODS: Dictionary[String, Array] = {
	"push": ["item...", "Add items at the end.", "the new length"],
	"pop": ["", "Take the last item off.", "the item, or null"],
	"shift": ["", "Take the first item off.", "the item, or null"],
	"unshift": ["item", "Add an item at the start.", "the new length"],
	"includes": ["item", "True if the list holds the item.", "true/false"],
	"indexOf": ["item", "Where the item is, -1 if it is not there.", "number"],
	"slice": ["start, end?", "A copy of the items from start up to (not with) end.", "list"],
	"splice": ["start, count?", "Take count items (all to the end) out from start.", "list"],
	"join": ["separator?", 'The items as one text, "," between them by default.', "text"],
	"reverse": ["", "Turn the list around, in place.", "the list"],
	"sort": ["", "Sort numbers or texts, in place.", "the list"],
	"concat": ["list", "A new list: this one, then the other.", "list"],
}
## Text methods: name -> [params, help, returns].
const TEXT_METHODS: Dictionary[String, Array] = {
	"toUpperCase": ["", "The text in capitals.", "text"],
	"toLowerCase": ["", "The text in small letters.", "text"],
	"includes": ["part", "True if the text holds the part.", "true/false"],
	"startsWith": ["part", "True if the text starts with the part.", "true/false"],
	"endsWith": ["part", "True if the text ends with the part.", "true/false"],
	"indexOf": ["part", "Where the part starts, -1 if it is not there.", "number"],
	"slice": ["start, end?", "The letters from start up to (not with) end.", "text"],
	"split": ["separator", "The pieces between the separators.", "list"],
	"trim": ["", "The text without spaces at either end.", "text"],
	"replace": ["part, with", "The text with every part replaced.", "text"],
}


## Put the docs of lists and text in [param host].
static func document(host: ScriptHost) -> void:
	var list: Array[ScriptDoc] = [ScriptDoc.field("length", "How many items.", "number")]
	for m: String in LIST_METHODS:
		list.append(_doc(m, LIST_METHODS[m]))
	host.types["List"] = list
	var words: Array[ScriptDoc] = [ScriptDoc.field("length", "How many letters.", "number")]
	for m: String in TEXT_METHODS:
		words.append(_doc(m, TEXT_METHODS[m]))
	host.types["Text"] = words


static func _doc(name: String, row: Array) -> ScriptDoc:
	var params: String = row[0]
	var help: String = row[1]
	var returns: String = row[2]
	return ScriptDoc.new(name, params, help, returns)


## Call the list method [param name].
static func list_method(list: Array, name: String, args: Array) -> Variant:
	var bad := _check(LIST_METHODS, "list", name, args)
	if bad:
		return bad
	match name:
		"push":
			list.append_array(args)
			return list.size()
		"pop":
			return list.pop_back()
		"shift":
			return list.pop_front()
		"unshift":
			list.push_front(args[0])
			return list.size()
		"includes":
			return ScriptValues.binary("in", args[0], list)
		"indexOf":
			for i in list.size():
				if ScriptValues.equals(list[i], args[0]):
					return i
			return -1
		"slice":
			return list.slice(_int(args, 0, 0), _int(args, 1, list.size()))
		"splice":
			var start := clampi(_int(args, 0, 0), 0, list.size())
			var count := clampi(_int(args, 1, list.size() - start), 0, list.size() - start)
			var out := list.slice(start, start + count)
			for i in count:
				list.remove_at(start)
			return out
		"join":
			var parts := PackedStringArray()
			for item: Variant in list:
				parts.append(ScriptValues.text(item))
			return (ScriptValues.text(args[0]) if args.size() > 0 else ",").join(parts)
		"reverse":
			list.reverse()
			return list
		"sort":
			list.sort()
			return list
		"concat":
			if not args[0] is Array:
				return ScriptValues.fail("concat needs a list")
			return list + (args[0] as Array)
	return ScriptValues.fail("list has no method '%s'" % name)


## Call the text method [param name].
static func text_method(s: String, name: String, args: Array) -> Variant:
	var bad := _check(TEXT_METHODS, "text", name, args)
	if bad:
		return bad
	var arg := ScriptValues.text(args[0]) if args.size() > 0 else ""
	match name:
		"toUpperCase":
			return s.to_upper()
		"toLowerCase":
			return s.to_lower()
		"includes":
			return s.contains(arg)
		"startsWith":
			return s.begins_with(arg)
		"endsWith":
			return s.ends_with(arg)
		"indexOf":
			return s.find(arg)
		"slice":
			var start := _int(args, 0, 0)
			return s.substr(start, _int(args, 1, s.length()) - start)
		"split":
			return Array(s.split(arg))
		"trim":
			return s.strip_edges()
		"replace":
			return s.replace(arg, ScriptValues.text(args[1]))
	return ScriptValues.fail("text has no method '%s'" % name)


static func _check(
	table: Dictionary[String, Array], what: String, name: String, args: Array
) -> ScriptValues.Failure:
	if not table.has(name):
		return ScriptValues.fail("%s has no method '%s'" % [what, name])
	var doc := _doc(name, table[name])
	if args.size() < doc.min_args() or (doc.max_args() >= 0 and args.size() > doc.max_args()):
		return ScriptValues.fail(
			"%s(%s) was given %d argument(s)" % [name, doc.params, args.size()]
		)
	return null


static func _int(args: Array, i: int, default: int) -> int:
	if i < args.size() and (typeof(args[i]) == TYPE_INT or typeof(args[i]) == TYPE_FLOAT):
		var f: float = args[i]
		return roundi(f)
	return default
