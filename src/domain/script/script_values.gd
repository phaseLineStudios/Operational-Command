class_name ScriptValues
extends RefCounted
## How script values behave: operators, truth, text, and the fields and methods of text,
## lists, objects and positions. Rules follow JavaScript where they can: + joins text, /
## always divides exactly, [code]==[/code] and [code]===[/code] are the same strict test,
## lists and objects compare by identity.


## A mistake while running; the run stops with [member message].
class Failure:
	extends RefCounted
	var message: String

	func _init(p_message: String) -> void:
		message = p_message


## A [Failure] with [param message].
static func fail(message: String) -> Failure:
	return Failure.new(message)


## JavaScript truth: false, 0, "", null are false; everything else (empty lists too) true.
static func truthy(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL:
			return false
		TYPE_BOOL:
			var b: bool = v
			return b
		TYPE_INT, TYPE_FLOAT:
			var n: float = v
			return n != 0.0 and not is_nan(n)
		TYPE_STRING:
			var s: String = v
			return s != ""
	return true


## [param v] as text: whole numbers without ".0", lists as "a, b".
static func text(v: Variant) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_FLOAT:
			var f: float = v
			if is_finite(f) and f == floorf(f) and absf(f) < 1e15:
				return str(int(f))
			return str(f)
		TYPE_ARRAY:
			var parts := PackedStringArray()
			for item: Variant in v:
				parts.append(text(item))
			return ",".join(parts)
		TYPE_DICTIONARY:
			var d: Dictionary = v
			var pairs := PackedStringArray()
			for k: Variant in d:
				pairs.append("%s: %s" % [k, text(d[k])])
			return "{%s}" % ", ".join(pairs)
		TYPE_VECTOR2:
			var p: Vector2 = v
			return "(%s, %s)" % [text(p.x), text(p.y)]
		TYPE_OBJECT:
			var o := v as ScriptObject
			return o.text() if o else "object"
	return str(v)


## The type's name in messages and docs.
static func type_of(v: Variant) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "true/false"
		TYPE_INT, TYPE_FLOAT:
			return "number"
		TYPE_STRING:
			return "text"
		TYPE_ARRAY:
			return "list"
		TYPE_DICTIONARY:
			return "object"
		TYPE_VECTOR2:
			return "position"
		TYPE_OBJECT:
			var o := v as ScriptObject
			return o.type_name() if o else "object"
	return "value"


## Strict equality: same type (numbers count as one) and value; lists, objects and game
## objects by identity.
static func equals(a: Variant, b: Variant) -> bool:
	var ta := typeof(a)
	var tb := typeof(b)
	var numbers := [TYPE_INT, TYPE_FLOAT]
	if ta in numbers and tb in numbers:
		var x: float = a
		var y: float = b
		return x == y
	if ta != tb:
		return false
	if ta in [TYPE_ARRAY, TYPE_DICTIONARY, TYPE_OBJECT]:
		return is_same(a, b)
	return a == b


static func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


## [param a] [param op] [param b].
static func binary(op: String, a: Variant, b: Variant) -> Variant:
	match op:
		"==", "===":
			return equals(a, b)
		"!=", "!==":
			return not equals(a, b)
		"+":
			if typeof(a) == TYPE_STRING or typeof(b) == TYPE_STRING:
				return text(a) + text(b)
			if typeof(a) == TYPE_VECTOR2 and typeof(b) == TYPE_VECTOR2:
				return (a as Vector2) + (b as Vector2)
		"-":
			if typeof(a) == TYPE_VECTOR2 and typeof(b) == TYPE_VECTOR2:
				return (a as Vector2) - (b as Vector2)
		"in":
			return _contains(b, a)
	if op in ["<", ">", "<=", ">="]:
		return _compare(op, a, b)
	if not (_is_number(a) and _is_number(b)):
		return fail("cannot use %s on %s and %s" % [op, type_of(a), type_of(b)])
	return _arithmetic(op, a, b)


static func _arithmetic(op: String, a: Variant, b: Variant) -> Variant:
	var both_int := typeof(a) == TYPE_INT and typeof(b) == TYPE_INT
	var x: float = a
	var y: float = b
	match op:
		"+":
			return (a as int) + (b as int) if both_int else x + y
		"-":
			return (a as int) - (b as int) if both_int else x - y
		"*":
			return (a as int) * (b as int) if both_int else x * y
		"/":
			if y == 0.0:
				return fail("division by zero")
			var q := x / y
			return int(q) if both_int and q == floorf(q) else q
		"%":
			if y == 0.0:
				return fail("division by zero")
			return (a as int) % (b as int) if both_int else fmod(x, y)
		"**":
			return pow(x, y)
	return fail("unknown operator " + op)


static func _compare(op: String, a: Variant, b: Variant) -> Variant:
	var ok := (
		(_is_number(a) and _is_number(b)) or (typeof(a) == TYPE_STRING and typeof(b) == TYPE_STRING)
	)
	if not ok:
		return fail("cannot compare %s with %s using %s" % [type_of(a), type_of(b), op])
	match op:
		"<":
			return a < b
		">":
			return a > b
		"<=":
			return a <= b
	return a >= b


static func _contains(container: Variant, item: Variant) -> Variant:
	match typeof(container):
		TYPE_DICTIONARY:
			return (container as Dictionary).has(item)
		TYPE_ARRAY:
			var list: Array = container
			return _index_of(list, item) >= 0
		TYPE_STRING:
			return (container as String).contains(text(item))
	return fail("'in' needs an object, list or text, not %s" % type_of(container))


static func _index_of(list: Array, item: Variant) -> int:
	for i in list.size():
		if equals(list[i], item):
			return i
	return -1


## [param op] [param v].
static func unary(op: String, v: Variant) -> Variant:
	if op == "!":
		return not truthy(v)
	if not _is_number(v):
		return fail("cannot use %s on %s" % [op, type_of(v)])
	return (
		-(v as float)
		if op == "-" and typeof(v) == TYPE_FLOAT
		else (-(v as int) if op == "-" else v)
	)


## The field [param name] of [param v].
static func get_member(v: Variant, name: String) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			return (v as Dictionary).get(name)
		TYPE_ARRAY, TYPE_STRING:
			if name == "length":
				return (v as Array).size() if v is Array else (v as String).length()
		TYPE_VECTOR2:
			if name == "x" or name == "y":
				return (v as Vector2).x if name == "x" else (v as Vector2).y
		TYPE_OBJECT:
			var o := v as ScriptObject
			if o:
				return o.field(name)
		TYPE_NIL:
			return fail("cannot read .%s of null (it does not exist)" % name)
	return fail("%s has no field '%s'" % [type_of(v), name])


## Set the field [param name] of [param v] to [param value]; gives the value.
static func set_member(v: Variant, name: String, value: Variant) -> Variant:
	if v is Dictionary:
		(v as Dictionary)[name] = value
		return value
	var o := v as ScriptObject
	if o:
		var r: Variant = o.set_field(name, value)
		return r if r is Failure else value
	return fail("cannot set .%s on %s" % [name, type_of(v)])


## [param v][[param i]].
static func get_index(v: Variant, i: Variant) -> Variant:
	if v is Dictionary:
		return (v as Dictionary).get(i if typeof(i) != TYPE_FLOAT else text(i))
	if (v is Array or v is String) and _is_number(i):
		var f: float = i
		var n: int = roundi(f)
		var size: int = (v as Array).size() if v is Array else (v as String).length()
		if n < 0 or n >= size:
			return null
		return (v as Array)[n] if v is Array else (v as String)[n]
	return fail("cannot index %s with %s" % [type_of(v), type_of(i)])


## Set [param v][[param i]] to [param value]; gives the value.
static func set_index(v: Variant, i: Variant, value: Variant) -> Variant:
	if v is Dictionary:
		(v as Dictionary)[i] = value
		return value
	if v is Array and _is_number(i):
		var list: Array = v
		var f: float = i
		var n: int = roundi(f)
		if n < 0 or n > 100000:
			return fail("list index %d is out of range" % n)
		if n >= list.size():
			list.resize(n + 1)
		list[n] = value
		return value
	return fail("cannot set an item of %s" % type_of(v))


## Call the method [param name] of [param v].
static func call_method(run: ScriptRun, v: Variant, name: String, args: Array) -> Variant:
	match typeof(v):
		TYPE_ARRAY:
			var list: Array = v
			return ScriptLists.list_method(list, name, args)
		TYPE_STRING:
			var s: String = v
			return ScriptLists.text_method(s, name, args)
		TYPE_VECTOR2:
			if name == "distanceTo" and args.size() == 1 and args[0] is Vector2:
				var to: Vector2 = args[0]
				return (v as Vector2).distance_to(to)
		TYPE_OBJECT:
			var o := v as ScriptObject
			if o:
				return o.method(run, name, args)
		TYPE_NIL:
			return fail("cannot call .%s() on null (it does not exist)" % name)
	return fail("%s has no method '%s'" % [type_of(v), name])


## What a for loop walks: [items, next index]; with [param keys], an object's keys.
static func iterator(v: Variant, keys: bool) -> Variant:
	if v is Dictionary:
		return [(v as Dictionary).keys() if keys else (v as Dictionary).values(), 0]
	if v is Array:
		return [range((v as Array).size()) if keys else (v as Array).duplicate(), 0]
	if v is String:
		var chars := []
		for c in v as String:
			chars.append(c)
		return [range(chars.size()) if keys else chars, 0]
	return fail("cannot loop over %s" % type_of(v))
