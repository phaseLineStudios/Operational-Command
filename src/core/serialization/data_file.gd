class_name DataFile
extends RefCounted
## Reads and writes versioned data files: JSON on disk, migrated to the current schema.
## [codeblock]
## var result := DataFile.read(path, CampaignData.migrator())
## if result.ok:
##     var campaign := CampaignData.from_dict(result.reader)
## [/codeblock]


## Outcome of [method read]. [member reader] is only meaningful when [member ok].
class ReadResult:
	extends RefCounted

	## True when the file was read and migrated.
	var ok: bool
	## Reader over the migrated data; collects field-level issues while loading.
	var reader: DictReader
	## Why reading failed; empty on success.
	var error: String

	func _init(p_ok: bool, p_reader: DictReader, p_error: String) -> void:
		ok = p_ok
		reader = p_reader
		error = p_error


## Read [param path] and upgrade it with [param migrator].
static func read(path: String, migrator: SchemaMigrator) -> ReadResult:
	var file := JsonFile.read(path)
	if not file.ok:
		return ReadResult.new(false, DictReader.new({}), file.error)
	var migrated := migrator.migrate(file.data)
	if not migrated.ok:
		return ReadResult.new(false, DictReader.new({}), "%s: %s" % [path, migrated.error])
	return ReadResult.new(true, DictReader.new(migrated.data, path.get_file()), "")


## Write [param data] to [param path], stamped with the migrator's current version.
static func write(path: String, migrator: SchemaMigrator, data: Dictionary) -> Error:
	var stamped := data.duplicate()
	stamped[SchemaMigrator.VERSION_KEY] = migrator.current_version()
	return JsonFile.write(path, stamped)
