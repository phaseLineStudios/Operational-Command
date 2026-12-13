class_name LogService
extends Node
## Project-wide logger, registered as the [code]Log[/code] autoload.
##
## Prints each entry at or above [member min_level], forwards warnings and
## errors to the engine's debugger, and keeps a bounded history that the
## debug menu can display.

## Emitted for every entry at or above [member min_level].
signal entry_logged(entry: LogEntry)

## Entries below this level are discarded.
@export var min_level: LogEntry.Level = LogEntry.Level.DEBUG
## Maximum number of entries kept in [method get_history].
@export_range(1, 100000) var history_size: int = 2000

var _history: Array[LogEntry] = []


## Log [param message] at TRACE level under [param category].
func trace(category: String, message: String) -> void:
	_log(LogEntry.Level.TRACE, category, message)


## Log [param message] at DEBUG level under [param category].
func debug(category: String, message: String) -> void:
	_log(LogEntry.Level.DEBUG, category, message)


## Log [param message] at INFO level under [param category].
func info(category: String, message: String) -> void:
	_log(LogEntry.Level.INFO, category, message)


## Log [param message] at WARN level under [param category].
func warn(category: String, message: String) -> void:
	_log(LogEntry.Level.WARN, category, message)


## Log [param message] at ERROR level under [param category].
func error(category: String, message: String) -> void:
	_log(LogEntry.Level.ERROR, category, message)


## Entries kept so far, oldest first. The returned array is a copy.
func get_history() -> Array[LogEntry]:
	return _history.duplicate()


## Forget all kept entries.
func clear_history() -> void:
	_history.clear()


func _log(level: LogEntry.Level, category: String, message: String) -> void:
	if level < min_level:
		return
	var entry := LogEntry.new(level, category, message, Time.get_ticks_msec())
	_history.append(entry)
	if _history.size() > history_size:
		_history = _history.slice(_history.size() - history_size)
	_emit_to_engine(entry)
	entry_logged.emit(entry)


func _emit_to_engine(entry: LogEntry) -> void:
	match entry.level:
		LogEntry.Level.ERROR:
			push_error(entry.format())
		LogEntry.Level.WARN:
			push_warning(entry.format())
		_:
			print(entry.format())
