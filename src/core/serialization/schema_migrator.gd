class_name SchemaMigrator
extends RefCounted
## Upgrades serialized data of one kind (scenario, terrain, save, ...) to the
## current schema version, one step at a time.
##
## Each step is a [Callable] taking the data at version N and returning it at
## version N + 1. Files written before versioning existed have no
## [constant VERSION_KEY] and are treated as version 0.
## [codeblock]
## var migrator := SchemaMigrator.new("scenario", [_v0_to_v1, _v1_to_v2])
## var result := migrator.migrate(raw)  # raw at any version 0..2
## [/codeblock]

## Key holding the schema version inside every serialized object.
const VERSION_KEY := "schema_version"


## Outcome of [method migrate]. [member data] is only meaningful when [member ok].
class MigrationResult:
	extends RefCounted

	## True when the data now matches the current version.
	var ok: bool
	## Data at the current version, with [constant VERSION_KEY] set.
	var data: Dictionary
	## Why migration failed; empty on success.
	var error: String

	func _init(p_ok: bool, p_data: Dictionary, p_error: String) -> void:
		ok = p_ok
		data = p_data
		error = p_error


## Name of the data kind, used in error messages.
var kind: String
## Ordered upgrade steps; step [code]i[/code] upgrades version [code]i[/code] to [code]i + 1[/code].
var _steps: Array[Callable]


func _init(p_kind: String, p_steps: Array[Callable]) -> void:
	kind = p_kind
	_steps = p_steps


## The version that [method migrate] produces.
func current_version() -> int:
	return _steps.size()


## Upgrade a deep copy of [param data] to [method current_version].
## Fails for data newer than this game knows, or when a step returns a non-dictionary.
func migrate(data: Dictionary) -> MigrationResult:
	var version: int = data.get(VERSION_KEY, 0)
	if version < 0 or version > current_version():
		return MigrationResult.new(
			false,
			{},
			(
				"%s has schema version %d; this build supports up to %d"
				% [kind, version, current_version()]
			)
		)
	var result := data.duplicate(true)
	while version < current_version():
		var upgraded: Variant = _steps[version].call(result)
		if not upgraded is Dictionary:
			return MigrationResult.new(
				false, {}, "%s migration step %d -> %d failed" % [kind, version, version + 1]
			)
		result = upgraded
		version += 1
	result[VERSION_KEY] = version
	return MigrationResult.new(true, result, "")


## Legacy enum index -> name for migration steps. Names pass through; anything
## else becomes null, so the loader falls back to its default.
static func enum_name(value: Variant, names: Array) -> Variant:
	if value is String and names.has(value):
		return value
	if value is int or value is float:
		var i: int = value
		if i >= 0 and i < names.size():
			return names[i]
	return null


## [param v] when it is a dictionary, else an empty one. For reading legacy fields.
static func dict_or_empty(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}
