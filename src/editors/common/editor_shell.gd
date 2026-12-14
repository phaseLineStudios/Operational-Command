class_name EditorShell
extends Control
## What every editor does with its document: open from the content list, save and save as (ids
## are file names), ask before unsaved changes are lost (also when the window closes), the
## Ctrl shortcuts for undo, redo, save and open, and short notices.
##
## Lies over the editor (full size, lets the mouse through) to host its dialogs.

## [param doc] is now the open document (after New or Open).
signal opened(doc: EditorDocument)
## The open document was written; an editor saves what belongs with it here.
signal saved(doc: EditorDocument)

const CONTENT_LOAD := preload("res://ui/controls/oc_menu_content_load.tscn")
const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")
const CONFIRMATION := preload("res://ui/controls/oc_menu_confirmation.tscn")
## Seconds a notice stays.
const NOTICE_S := 3.0
## Allowed ids: lower case letters, digits and underscores.
const ID_PATTERN := "^[a-z0-9_]+$"

## Shells in the tree; the game quits by itself again once the last one leaves.
static var _count := 0

## Content kind edited, e.g. "terrains".
@export var kind := ""
## What the content is called in messages, e.g. "terrain".
@export var noun := ""

## The open document; null before New or Open.
var document: EditorDocument
## Builds the resource for an opened file: [code]func(id) -> Resource[/code]; defaults to
## [method ContentService.fresh].
var reader: Callable

var _list: OCMenuContentLoad
var _name_dialog: OCMenuWindow
var _name: LineEdit
var _ask: OCMenuConfirmation
var _discard: Button
var _notice: Label
var _after: Callable
var _id_check := RegEx.create_from_string(ID_PATTERN)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count += 1
	get_tree().set_auto_accept_quit(false)
	_list = CONTENT_LOAD.instantiate()
	_name_dialog = WINDOW.instantiate()
	_ask = CONFIRMATION.instantiate()
	for d: OCMenuWindow in [_list, _name_dialog, _ask]:
		d.visible = false
		add_child(d)
		d.cancel_pressed.connect(d.hide)
		d.close_pressed.connect(d.hide)
	_list.window_title = "Open %s" % noun.capitalize()
	_list.ok_pressed.connect(_open_selected)
	_list.content_list.item_activated.connect(_open_selected.unbind(1))
	_name = LineEdit.new()
	_name.placeholder_text = "id (lower case letters, digits, _)"
	_name.text_submitted.connect(_save_named.unbind(1))
	(_name_dialog.get_node("%Slot") as Control).add_child(_name)
	_name_dialog.window_title = "Save %s As" % noun.capitalize()
	_name_dialog.ok_pressed.connect(_save_named)
	for cancelled: Signal in [_name_dialog.cancel_pressed, _name_dialog.close_pressed]:
		cancelled.connect(func() -> void: _after = Callable())
	_ask.window_title = "Unsaved Changes"
	_ask.ok_pressed.connect(_save_then_continue)
	_discard = Button.new()
	_discard.text = "Don't Save"
	_discard.pressed.connect(_continue)
	var buttons := _ask.get_node("%OkButton").get_parent()
	buttons.add_child(_discard)
	buttons.move_child(_discard, _ask.get_node("%OkButton").get_index())
	_notice = Label.new()
	_notice.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24
	)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notice.visible = false
	add_child(_notice)


func _exit_tree() -> void:
	_count -= 1
	if _count == 0:
		get_tree().set_auto_accept_quit(true)


## Make [param doc] the open document.
func open_document(doc: EditorDocument) -> void:
	document = doc
	opened.emit(doc)


## Run [param then] once the open document's changes are saved or let go (asks if needed).
func guard(then: Callable) -> void:
	_after = then
	if document and document.dirty():
		_ask.description = "Save changes to %s before going on?" % _title()
		_ask.popup_centered()
	else:
		_continue()


## Pick a file to open (after the unsaved check).
func request_open() -> void:
	guard(_show_list)


## Save the open document; one never saved asks for an id first.
func save() -> void:
	if document == null:
		return
	if not document.saved_before:
		save_as()
		return
	_write()


## Ask for an id and save the open document under it.
func save_as() -> void:
	if document == null:
		return
	var id: String = document.resource.get("id")
	_name.text = id
	_name_dialog.popup_centered()
	_name.grab_focus()


## Show [param text] for a moment.
func notify(text: String) -> void:
	_notice.text = text
	_notice.visible = true
	_notice.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(NOTICE_S)
	tween.tween_property(_notice, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_notice.hide)


## Leave to the main menu (after the unsaved check).
func request_exit() -> void:
	guard(Session.goto.bind(Session.Screen.MAIN_MENU))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		guard(get_tree().quit)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not (key.ctrl_pressed or key.meta_pressed):
		return
	var used := true
	match key.keycode:
		KEY_Z when key.shift_pressed:
			_redo()
		KEY_Z:
			_undo()
		KEY_Y:
			_redo()
		KEY_S when key.shift_pressed:
			save_as()
		KEY_S:
			save()
		KEY_O:
			request_open()
		_:
			used = false
	if used:
		get_viewport().set_input_as_handled()


func _undo() -> void:
	if document and not document.history.undo():
		notify("Nothing to undo")


func _redo() -> void:
	if document and not document.history.redo():
		notify("Nothing to redo")


func _title() -> String:
	var id: String = document.resource.get("id")
	return id if id else "the new %s" % noun


func _show_list() -> void:
	var list := _list.content_list
	list.clear()
	for id in Content.ids(kind):
		list.add_item(id)
	_list.popup_centered_ratio(0.5)


func _open_selected() -> void:
	var picked := _list.content_list.get_selected_items()
	if picked.is_empty():
		return
	var id := _list.content_list.get_item_text(picked[0])
	_list.hide()
	var res: Resource = reader.call(id) if reader.is_valid() else Content.fresh(kind, id)
	if res == null:
		notify("Cannot open %s '%s'" % [noun, id])
		return
	open_document(EditorDocument.new(kind, res, true))
	notify("Opened %s" % id)


func _save_named() -> void:
	var id := _name.text.strip_edges()
	if _id_check.search(id) == null:
		notify("Use lower case letters, digits and _ only")
		return
	_name_dialog.hide()
	document.resource.set("id", id)
	_write()


func _write() -> void:
	var err := Content.save(kind, document.resource)
	if err != OK:
		notify("Save failed: %s" % error_string(err))
		_after = Callable()
		return
	saved.emit(document)
	document.mark_saved()
	notify("Saved %s" % document.resource.get("id"))
	if _after.is_valid():
		_continue()


func _save_then_continue() -> void:
	_ask.hide()
	save()


func _continue() -> void:
	_ask.hide()
	var then := _after
	_after = Callable()
	if then.is_valid():
		then.call()
