class_name EngineLogTap
extends Logger
## Catches what the engine prints and reports (prints, warnings, errors, from any thread) so
## [LogService] can keep it in its history. Lines [LogService] itself echoed are skipped.

## Set by [LogService] while it echoes an entry to the engine (so that echo is not caught).
var echoing := false
var _lock := Mutex.new()
var _pending: Array[LogEntry] = []


## The lines caught since the last call, oldest first.
func take() -> Array[LogEntry]:
	_lock.lock()
	var out := _pending
	_pending = []
	_lock.unlock()
	return out


func _log_message(message: String, error: bool) -> void:
	_add(LogEntry.Level.ERROR if error else LogEntry.Level.INFO, message.strip_edges())


func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtraces: Array[ScriptBacktrace]
) -> void:
	var level := LogEntry.Level.WARN if error_type == ERROR_TYPE_WARNING else LogEntry.Level.ERROR
	var text := rationale if rationale else code
	_add(level, "%s (%s:%d in %s)" % [text, file, line, function])


func _add(level: LogEntry.Level, text: String) -> void:
	if echoing or text.is_empty():
		return
	_lock.lock()
	_pending.append(LogEntry.new(level, "Engine", text, Time.get_ticks_msec()))
	_lock.unlock()
