class_name DictReader
extends RefCounted
## Typed, forgiving access to a parsed JSON object.
##
## Every getter returns its default when the key is missing. When the key is
## present but holds the wrong type, the getter also records an issue, such as
## [code]units[2].cost: expected number, got String[/code]. Child readers share
## the same issue list, so one reader collects every problem in a file.

## Problems found so far, shared with every child reader.
var issues: Array[String]

var _data: Dictionary
var _path: String


func _init(data: Dictionary, path: String = "", shared_issues: Array[String] = []) -> void:
	_data = data
	_path = path
	issues = shared_issues


## True when [param key] is present, whatever its value.
func has(key: String) -> bool:
	return _data.has(key)


## Keys of the object, as strings (JSON object keys always are).
func keys() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in _data:
		out.append(str(k))
	return out


## A deep copy of the whole object.
func to_dict() -> Dictionary:
	return _data.duplicate(true)


## The value under [param key] without any type check.
func raw(key: String, default: Variant = null) -> Variant:
	return _data.get(key, default)


func string(key: String, default: String = "") -> String:
	var v: Variant = _data.get(key)
	if v == null:
		return default
	if v is String or v is StringName:
		return str(v)
	_issue(key, "string", v)
	return default


## A number; accepts JSON integers and floats.
func number(key: String, default: float = 0.0) -> float:
	var v: Variant = _data.get(key)
	if v == null:
		return default
	if v is float or v is int:
		return v
	_issue(key, "number", v)
	return default


## A whole number. JSON parses every number as float, so whole floats are accepted.
func integer(key: String, default: int = 0) -> int:
	var v: Variant = _data.get(key)
	if v == null:
		return default
	if v is int:
		return v
	if v is float:
		var f: float = v
		if is_equal_approx(f, roundf(f)):
			return roundi(f)
	_issue(key, "whole number", v)
	return default


func boolean(key: String, default: bool = false) -> bool:
	var v: Variant = _data.get(key)
	if v == null:
		return default
	if v is bool:
		return v
	_issue(key, "boolean", v)
	return default


## A vector stored as [code]{"x": .., "y": ..}[/code] or [code][x, y][/code].
func vec2(key: String, default: Vector2 = Vector2.ZERO) -> Vector2:
	var v: Variant = _data.get(key)
	if v == null:
		return default
	var parsed: Variant = parse_vec2(v)
	if parsed == null:
		_issue(key, "vector {x, y}", v)
		return default
	return parsed


## A colour stored as an HTML hex string ("ff0000", "#ff000080") or a named colour.
func color(key: String, default: Color = Color.WHITE) -> Color:
	var v: Variant = _data.get(key)
	if v == null:
		return default
	if v is String:
		var text: String = v
		var invalid := Color(-1, -1, -1, -1)
		var parsed := Color.from_string(text, invalid)
		if parsed != invalid:
			return parsed
	_issue(key, "colour", v)
	return default


## A list of vectors, each in a form [method vec2] accepts.
func vec2_list(key: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	var list := _list(key)
	for i in list.size():
		var parsed: Variant = parse_vec2(list[i])
		if parsed == null:
			_issue("%s[%d]" % [key, i], "vector {x, y}", list[i])
		else:
			var point: Vector2 = parsed
			out.append(point)
	return out


## A list of strings; non-string entries are reported and skipped.
func strings(key: String) -> Array[String]:
	var out: Array[String] = []
	var list := _list(key)
	for i in list.size():
		if list[i] is String:
			out.append(list[i])
		else:
			_issue("%s[%d]" % [key, i], "string", list[i])
	return out


## A list of whole numbers; other entries are reported and skipped.
func integers(key: String) -> Array[int]:
	var out: Array[int] = []
	var list := _list(key)
	for i in list.size():
		var v: Variant = list[i]
		if v is int or v is float:
			var n: float = v
			if is_equal_approx(n, roundf(n)):
				out.append(roundi(n))
				continue
		_issue("%s[%d]" % [key, i], "whole number", v)
	return out


## An enum value stored by name (current format) or by index (legacy files).
## [param names] is the enum's [code]keys()[/code]; returns the index into it.
func enum_index(key: String, names: Array, default: int) -> int:
	var v: Variant = _data.get(key)
	if v == null:
		return default
	if v is String and names.has(v):
		return names.find(v)
	if v is int or v is float:
		var i: int = v
		if i >= 0 and i < names.size():
			return i
	_issue(key, "one of %s" % [names], v)
	return default


## The object under [param key] as a plain dictionary; empty when missing or not an object.
func dictionary(key: String) -> Dictionary:
	var v: Variant = _data.get(key)
	if v is Dictionary:
		return v
	if v != null:
		_issue(key, "object", v)
	return {}


## Reader over the object under [param key]; empty when missing or not an object.
func child(key: String) -> DictReader:
	var v: Variant = _data.get(key)
	if v is Dictionary:
		var d: Dictionary = v
		return DictReader.new(d, _join(key), issues)
	if v != null:
		_issue(key, "object", v)
	return DictReader.new({}, _join(key), issues)


## Readers over each object in the list under [param key]. Other entries are reported and
## read as empty objects, so list positions (which other data may refer to) stay the same.
func children(key: String) -> Array[DictReader]:
	var out: Array[DictReader] = []
	var list := _list(key)
	for i in list.size():
		var item: Variant = list[i]
		if item is Dictionary:
			var d: Dictionary = item
			out.append(DictReader.new(d, "%s[%d]" % [_join(key), i], issues))
		else:
			_issue("%s[%d]" % [key, i], "object", item)
			out.append(DictReader.new({}, "%s[%d]" % [_join(key), i], issues))
	return out


## Parse [code]{"x","y"}[/code] or [code][x, y][/code] into a Vector2, or null when neither.
static func parse_vec2(v: Variant) -> Variant:
	if v is Dictionary:
		var d: Dictionary = v
		return _vec2_from(d.get("x"), d.get("y"))
	if v is Array:
		var a: Array = v
		if a.size() >= 2:
			return _vec2_from(a[0], a[1])
	return null


static func _vec2_from(x: Variant, y: Variant) -> Variant:
	if not (x is float or x is int) or not (y is float or y is int):
		return null
	var xf: float = x
	var yf: float = y
	return Vector2(xf, yf)


## Serialize a vector the way [method vec2] reads it.
static func vec2_to_dict(v: Vector2) -> Dictionary:
	return {"x": v.x, "y": v.y}


func _list(key: String) -> Array:
	var v: Variant = _data.get(key)
	if v is Array:
		return v
	if v != null:
		_issue(key, "list", v)
	return []


func _join(key: String) -> String:
	return key if _path.is_empty() else "%s.%s" % [_path, key]


func _issue(key: String, expected: String, got: Variant) -> void:
	issues.append("%s: expected %s, got %s" % [_join(key), expected, type_string(typeof(got))])
