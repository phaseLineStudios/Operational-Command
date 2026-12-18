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
## The game's CRT theme, and what the editors change in it (denser, smaller text).
const CRT_THEME := preload("res://assets/themes/crt.tres")
const EDITOR_THEME := preload("res://assets/themes/editor.tres")
## Seconds a notice stays.
const NOTICE_S := 3.0
## Allowed ids: lower case letters, digits and underscores.
const ID_PATTERN := "^[a-z0-9_]+$"
const TOOLTIP_DELAY := "gui/timers/tooltip_delay_sec"

## Shells in the tree, oldest first (an editor can open another inside it); the game quits by
## itself again once the last one leaves.
static var _shells: Array[EditorShell] = []
# What the game had before the first editor opened: tooltip delay, low processor mode.
static var _game_tooltip_delay := 0.5
static var _game_low_processor := false
static var _look: Theme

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
var _replace: OCMenuConfirmation
var _replace_id := ""
var _discard: Button
var _notice: PanelContainer
var _notice_text: Label
var _after: Callable
var _id_check := RegEx.create_from_string(ID_PATTERN)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var editor := get_parent() as Control
	if editor:
		editor.theme = look()
	if _shells.is_empty():
		_enter_editing()
	_shells.append(self)
	get_tree().set_auto_accept_quit(false)
	_list = CONTENT_LOAD.instantiate()
	_name_dialog = WINDOW.instantiate()
	_ask = CONFIRMATION.instantiate()
	_replace = CONFIRMATION.instantiate()
	for d: OCMenuWindow in [_list, _name_dialog, _ask, _replace]:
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
	_replace.window_title = "Replace %s" % noun.capitalize()
	_replace.ok_pressed.connect(func() -> void: _write_as(_replace_id))
	for cancelled: Signal in [
		_name_dialog.cancel_pressed,
		_name_dialog.close_pressed,
		_replace.cancel_pressed,
		_replace.close_pressed,
	]:
		cancelled.connect(func() -> void: _after = Callable())
	_ask.window_title = "Unsaved Changes"
	_ask.ok_pressed.connect(_save_then_continue)
	_discard = Button.new()
	_discard.text = "Don't Save"
	_discard.pressed.connect(_continue)
	var buttons := _ask.get_node("%OkButton").get_parent()
	buttons.add_child(_discard)
	buttons.move_child(_discard, _ask.get_node("%OkButton").get_index())
	# a framed note low in the middle, above the status bar, where it is seen
	_notice = PanelContainer.new()
	_notice.theme_type_variation = &"EditorSide"
	_notice_text = Label.new()
	_notice.add_child(_notice_text)
	_notice.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 64
	)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.visible = false
	add_child(_notice)


## The editors' theme: the CRT theme with [constant EDITOR_THEME] over it.
static func look() -> Theme:
	if _look == null:
		_look = CRT_THEME.duplicate()
		_look.merge_with(EDITOR_THEME)
	return _look


## A section heading in [param box], e.g. "// STATS".
static func section(box: Container, text: String) -> Label:
	var label := Label.new()
	label.text = "// " + text.to_upper()
	label.theme_type_variation = &"SectionLabel"
	box.add_child(with_icon(label, text))
	return label


## [param label] in a row after the icon of [param text] (if it has one), tinted like the text;
## the row, or the label alone without an icon.
static func with_icon(label: Label, text: String) -> Control:
	var icon := EditorIcons.for_text(text)
	if icon == null:
		return label
	var row := HBoxContainer.new()
	var picture := TextureRect.new()
	picture.texture = icon
	picture.custom_minimum_size = Vector2(14, 14)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	row.add_child(label)
	# the label's theme colour is known once it is in the tree
	label.ready.connect(
		func() -> void: picture.modulate = label.get_theme_color(&"font_color", &"SectionLabel")
	)
	return row


func _exit_tree() -> void:
	_shells.erase(self)
	if _shells.is_empty():
		get_tree().set_auto_accept_quit(true)
		ProjectSettings.set_setting(TOOLTIP_DELAY, _game_tooltip_delay)
		OS.low_processor_usage_mode = _game_low_processor


# Editors show help on hover at once, and redraw only when something changes (an editor sits
# still most of the time; a full 4K redraw every frame cost half the frame rate).
static func _enter_editing() -> void:
	_game_tooltip_delay = ProjectSettings.get_setting(TOOLTIP_DELAY, 0.5)
	_game_low_processor = OS.low_processor_usage_mode
	ProjectSettings.set_setting(TOOLTIP_DELAY, 0.01)  # CodeEdit's timers refuse 0
	OS.low_processor_usage_mode = true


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
	_notice_text.text = text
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
	# Every shell hears the close; the newest asks for all of them in turn, then quits.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _shells and _shells[-1] == self:
		_close_from(_shells.size() - 1)


static func _close_from(i: int) -> void:
	if i < 0:
		(Engine.get_main_loop() as SceneTree).quit()
	else:
		_shells[i].guard(_close_from.bind(i - 1))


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
	var icon := EditorIcons.for_text(kind)
	list.fixed_icon_size = Vector2i(16, 16)
	for id in Content.ids(kind):
		var flag: Texture2D = null  # units show their faction's flag
		var u := Content.unit(id) if kind == "units" else null  # null too when unreadable
		if u:
			var faction := Content.unit_category(u.category_id)
			flag = Paths.texture(faction.editor_icon_path) if faction else null
		list.add_item(id, flag if flag else icon)
	_list.popup_centered_ratio(0.5)


func _open_selected() -> void:
	var picked := _list.content_list.get_selected_items()
	if picked.is_empty():
		return
	var id := _list.content_list.get_item_text(picked[0])
	_list.hide()
	notify("Opening %s..." % id)  # a large map takes seconds to read and draw: say so first
	await get_tree().process_frame
	await get_tree().process_frame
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
	var own: String = document.resource.get("id")
	if id in Content.ids(kind) and not (document.saved_before and id == own):
		_replace_id = id
		_replace.description = "'%s' already exists. Replace it?" % id
		_replace.popup_centered()
		return
	_write_as(id)


func _write_as(id: String) -> void:
	_replace.hide()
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
