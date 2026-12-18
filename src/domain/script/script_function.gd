class_name ScriptFunction
extends RefCounted
## A function of a compiled script: where it starts, its parameters and how many local slots
## it needs.

var name := ""
## The script the function was written in; its instructions run there.
var code: ScriptCode
## The first instruction (an index, not an offset in [member ScriptCode.ops]).
var entry := 0
var params: Array[String] = []
## Parameters that may be left out (they have a default).
var optional := 0
## Local slots, parameters first.
var locals := 0
var line := 0
