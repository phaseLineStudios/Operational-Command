class_name ScriptDoc
extends RefCounted
## The documentation of one function, value, field, method or event scripts can use. The
## docs dialog and docs/scripting.md are made from these, and the compiler checks argument
## counts with them.

var name := ""
## Parameters as written in the docs: "text, voice?" (? marks one that may be left out,
## ... any number more).
var params := ""
## What it does, one or two sentences.
var help := ""
## Section in the docs, e.g. "Units".
var group := ""
## What it gives back, e.g. "Unit or null"; "" for nothing.
var returns := ""
## A short example line.
var example := ""
## A function (or method), not a value (or field).
var is_function := true


func _init(
	p_name: String, p_params: String, p_help: String, p_returns := "", p_example := ""
) -> void:
	name = p_name
	params = p_params
	help = p_help
	returns = p_returns
	example = p_example


## The doc of a value or field rather than a function.
static func field(p_name: String, p_help: String, p_returns: String) -> ScriptDoc:
	var d := ScriptDoc.new(p_name, "", p_help, p_returns)
	d.is_function = false
	return d


## How it is called, e.g. "radio(text, voice?)".
func signature() -> String:
	return "%s(%s)" % [name, params] if is_function else name


## The fewest arguments a call needs.
func min_args() -> int:
	var n := 0
	for p in _param_list():
		if p.ends_with("?") or p.ends_with("..."):
			break
		n += 1
	return n


## The most arguments a call takes; -1 for any number.
func max_args() -> int:
	var list := _param_list()
	if not list.is_empty() and list[-1].ends_with("..."):
		return -1
	return list.size()


func _param_list() -> PackedStringArray:
	return params.split(",", false) if params.strip_edges() != "" else PackedStringArray()
