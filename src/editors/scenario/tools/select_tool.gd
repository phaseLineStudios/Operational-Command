class_name SelectTool
extends ScenarioTool
## What the mouse does on the scenario map when no other tool is in use: click selects, drag
## moves, Ctrl+drag links a trigger, double-click configures, right-click opens a menu.

const MENU_CONFIGURE := 0
const MENU_DELETE := 1
const MENU_UNLINK := 2

var _drag: ScenarioPick
var _drag_before: Dictionary = {}
var _link_from: ScenarioPick
var _menu: PopupMenu
var _menu_pick: ScenarioPick


func _init(p_editor: ScenarioEditor, menu: PopupMenu) -> void:
	super(p_editor)
	_menu = menu
	_menu.id_pressed.connect(_on_menu)
	hints = PackedStringArray(
		[
			"LMB - Select / drag",
			"Ctrl+drag - Link trigger",
			"Dbl-click - Configure",
			"Del - Delete",
			"MMB - Pan",
			"Wheel - Zoom",
		]
	)


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	mouse_m = pos_m
	var data := editor.doc_data()
	var mpp := editor.view.metres_per_pixel()
	var mb := event as InputEventMouseButton
	var pick := ScenarioOverlay.pick_at(data, pos_m, mpp)
	if event is InputEventMouseMotion:
		editor.hover = pick
		if _drag:
			ScenarioEdits.move(data, _drag, pos_m.clamp(Vector2.ZERO, editor.model.size_m()))
	elif mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		if mb.double_click and pick:
			editor.configure_requested.emit(pick)
		elif mb.ctrl_pressed and pick and pick.kind in ScenarioOverlay.LINKABLE:
			_link_from = pick
		else:
			editor.select(pick)
			if pick:
				_drag = pick
				_drag_before = ScenarioEdits.snapshot(data)
	elif mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if _link_from:
			_link(data, _link_from, pick)
			_link_from = null
		elif _drag:
			_drag = null
			editor.record("Move", _drag_before)
	elif mb and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		_open_menu(pick, mb.global_position)
	else:
		return false
	editor.view.redraw_overlay()
	return true


func key(_event: InputEventKey) -> bool:
	return false


func draw(canvas: Control, mpp: float) -> void:
	if _link_from and mouse_m.is_finite():
		var from := ScenarioEdits.position_of(editor.doc_data(), _link_from)
		canvas.draw_dashed_line(from, mouse_m, ScenarioOverlay.LINK_COLOR, 2 * mpp, 8 * mpp)


func deactivate() -> void:
	_drag = null
	_link_from = null


func _link(data: ScenarioData, from: ScenarioPick, to: ScenarioPick) -> void:
	if to == null or to.equals(from):
		return
	var before := ScenarioEdits.snapshot(data)
	if ScenarioEdits.link(data, from, to):
		editor.record("Link", before)
	else:
		editor.shell.notify("Link a trigger to a unit, a slot or a task")


func _open_menu(pick: ScenarioPick, at: Vector2) -> void:
	_menu_pick = pick
	_menu.clear()
	if pick == null:
		_menu.add_item("No actions here")
		_menu.set_item_disabled(0, true)
	else:
		_menu.add_item("Configure", MENU_CONFIGURE)
		if ScenarioEdits.has_links(editor.doc_data(), pick):
			_menu.add_item("Clear links", MENU_UNLINK)
		_menu.add_separator()
		_menu.add_item("Delete", MENU_DELETE)
	_menu.position = Vector2i(at)
	_menu.reset_size()
	_menu.popup()


func _on_menu(id: int) -> void:
	if _menu_pick == null:
		return
	if id == MENU_CONFIGURE:
		editor.configure_requested.emit(_menu_pick)
	elif id == MENU_DELETE:
		editor.delete(_menu_pick)
	elif id == MENU_UNLINK:
		var data := editor.doc_data()
		var before := ScenarioEdits.snapshot(data)
		ScenarioEdits.clear_links(data, _menu_pick)
		editor.record("Clear links", before)
