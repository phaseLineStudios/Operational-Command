class_name ScriptHost
extends RefCounted
## What the world around a script offers it: functions, named values (e.g. [code]Math[/code],
## [code]trigger[/code]) and events. The compiler checks names and argument counts against
## [member docs]; a run calls [method call_function] and [method value].
##
## This base offers the language's own functions; the mission's host adds the game's.

## Every function and named value scripts may use, by name.
var docs: Dictionary[String, ScriptDoc] = {}
## Event handlers the mission script may define: name -> its doc.
var events: Dictionary[String, ScriptDoc] = {}
## Fields and methods of the objects scripts get, documented per type ("Unit", "List", ...).
var types: Dictionary[String, Array] = {}
## Draws Math.random; a mission sets its own so replays match.
var rng := RandomNumberGenerator.new()


func _init() -> void:
	ScriptBuiltins.document(self)


## Add the doc [param doc] of a function or named value.
func add(doc: ScriptDoc) -> void:
	docs[doc.name] = doc


## True if [param name] is a function scripts may call.
func has_function(name: String) -> bool:
	return docs.has(name) and docs[name].is_function


## True if [param name] is a value scripts may read.
func has_value(name: String) -> bool:
	return docs.has(name) and not docs[name].is_function


## Call the function [param name] for [param run]; a wait is asked for on the run.
func call_function(run: ScriptRun, name: String, args: Array) -> Variant:
	return ScriptBuiltins.call_function(run, name, args)


## The named value [param name] for [param run].
func value(_run: ScriptRun, name: String) -> Variant:
	return ScriptBuiltins.value(self, name)


## A problem with the literal [param arg] passed as argument [param index] of [param name]
## (e.g. an objective that does not exist), "" if none.
func check_literal(_name: String, _index: int, _arg: Variant) -> String:
	return ""
