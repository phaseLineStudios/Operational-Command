class_name JsonFile
extends RefCounted
## Reads and writes JSON object files.
##
## Reads report failure through [JsonFile.ReadResult] instead of returning an
## empty dictionary, so callers cannot mistake a broken file for an empty one.
## Writes go to a temporary file that is renamed over the target, so a crash
## mid-write never leaves a half-written save behind.


## Outcome of [method read]. [member data] is only meaningful when [member ok].
class ReadResult:
	extends RefCounted

	## True when the file was read and parsed into a JSON object.
	var ok: bool
	## Parsed top-level object.
	var data: Dictionary
	## Why the read failed; empty on success.
	var error: String

	func _init(p_ok: bool, p_data: Dictionary, p_error: String) -> void:
		ok = p_ok
		data = p_data
		error = p_error


## Read [param path] and parse it as a JSON object.
static func read(path: String) -> ReadResult:
	if not FileAccess.file_exists(path):
		return ReadResult.new(false, {}, "File not found: %s" % path)
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty() and FileAccess.get_open_error() != OK:
		return ReadResult.new(
			false, {}, "Cannot open %s: %s" % [path, error_string(FileAccess.get_open_error())]
		)
	var json := JSON.new()
	if json.parse(text) != OK:
		return ReadResult.new(
			false,
			{},
			(
				"Invalid JSON in %s, line %d: %s"
				% [path, json.get_error_line(), json.get_error_message()]
			)
		)
	if not json.data is Dictionary:
		return ReadResult.new(false, {}, "Top level of %s is not a JSON object" % path)
	var data: Dictionary = json.data
	return ReadResult.new(true, data, "")


## Write [param data] to [param path] as indented JSON, replacing the file atomically.
## Creates missing parent directories. Returns [constant OK] or the failing error code.
static func write(path: String, data: Dictionary) -> Error:
	var dir_err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if dir_err != OK:
		return dir_err
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp_path)
		return write_err
	return DirAccess.rename_absolute(tmp_path, path)
