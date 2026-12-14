class_name EditorDocument
extends RefCounted
## One piece of content open in an editor: its content kind, the resource being edited and its
## undo history. Unsaved when the history moved since the last save.

## The history moved, or the document was saved.
signal changed

## Content kind ([ContentService] folder), e.g. "terrains".
var kind: String
## The resource being edited (has [code]id[/code] and [code]to_dict()[/code]).
var resource: Resource
## Saved at least once under its id (a new document asks for one first).
var saved_before := false
## Undo / redo of every change.
var history := UndoRedo.new()

var _saved_version := 0
var _dying := false


func _init(p_kind: String, p_resource: Resource, from_file := false) -> void:
	kind = p_kind
	resource = p_resource
	saved_before = from_file
	_saved_version = history.get_version()
	history.version_changed.connect(_on_version_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_dying = true
		history.free()


func _on_version_changed() -> void:
	if not _dying:  # freeing the history reports a change; nobody should hear it
		changed.emit()


## Record a change named [param action_name]: [param do] makes it, [param undo] takes it back.
## [param done] when the change is already made (e.g. painted while dragging). With [param merge]
## a change right after one of the same name joins it (typing, dragging a slider).
func act(action_name: String, do: Callable, undo: Callable, done := false, merge := false) -> void:
	history.create_action(action_name, UndoRedo.MERGE_ENDS if merge else UndoRedo.MERGE_DISABLE)
	history.add_do_method(do)
	history.add_undo_method(undo)
	history.commit_action(not done)


## Copy every stored script property of [param from] onto [param to] (undo puts a resource
## back this way, keeping the object editors hold).
static func copy_stored(from: Object, to: Object) -> void:
	for p: Dictionary in to.get_property_list():
		var usage: int = p["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			var prop: StringName = p["name"]
			to.set(prop, from.get(prop))


## Changed since it was opened or last saved.
func dirty() -> bool:
	return history.get_version() != _saved_version


## The document was written to its file.
func mark_saved() -> void:
	_saved_version = history.get_version()
	saved_before = true
	changed.emit()


## Names of the changes that can be undone, oldest first.
func past() -> PackedStringArray:
	var out := PackedStringArray()
	for i in history.get_current_action() + 1:
		out.append(history.get_action_name(i))
	return out


## Names of the changes that can be redone, next first.
func future() -> PackedStringArray:
	var out := PackedStringArray()
	for i in range(history.get_current_action() + 1, history.get_history_count()):
		out.append(history.get_action_name(i))
	return out
