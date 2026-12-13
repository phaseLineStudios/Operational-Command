class_name LogEntry
extends RefCounted
## One immutable log record produced by [LogService].

## Severity, ordered from most to least verbose.
enum Level { TRACE, DEBUG, INFO, WARN, ERROR }

## Severity of this entry.
var level: Level
## Subsystem that produced the entry, e.g. "Sim" or "ContentDB".
var category: String
## Human-readable message.
var message: String
## Milliseconds since engine start when the entry was created.
var time_msec: int


func _init(p_level: Level, p_category: String, p_message: String, p_time_msec: int) -> void:
	level = p_level
	category = p_category
	message = p_message
	time_msec = p_time_msec


## Format as a single line, e.g. "[  12.345] WARN  Sim: unit stuck".
func format() -> String:
	var level_name: String = Level.keys()[level]
	return "[%9.3f] %-5s %s: %s" % [time_msec / 1000.0, level_name, category, message]
