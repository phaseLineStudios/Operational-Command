class_name ScenarioEditor
extends Control
## The scenario editor: place units, player slots, tasks and triggers on the map, drag them, link
## triggers to what they hold back, draw on the map, with undo and the usual file handling.
##
## Without a tool: click selects, drag moves, Ctrl+drag from a trigger (or to one) links,
## double-click or the right-click menu configures, Delete deletes.

## The author asked to configure [param pick] (double-click or the right-click menu).
signal configure_requested(pick: ScenarioPick)
## The tool changed (null: none).
signal tool_changed(tool: ScenarioTool)

const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")
const MENU_CONFIGURE := 0
const MENU_DELETE := 1

## The open document; null before New or Open.
var doc: EditorDocument
var model: TerrainModel
var tool: ScenarioTool
var selected: ScenarioPick
var hover: ScenarioPick
var overlay := ScenarioOverlay.new()
var _drag: ScenarioPick
var _drag_before: Dictionary = {}
var _link_from: ScenarioPick
var _context_pick: ScenarioPick
var _new_dialog: OCMenuWindow
var _new_title: LineEdit
var _new_terrain: OptionButton
var _brushes: Dictionary[String, TerrainBrush] = {}

@onready var shell: EditorShell = $Shell
@onready var view: EditorMapView = %MapView
@onready var palette: ScenarioPalette = %Palette
@onready var _tree: ScenarioTree = %SceneTree
@onready var _history: ItemList = %History
@onready var _hint: Label = %ToolHint
@onready var _mouse: Label = %MousePosition
@onready var _context: PopupMenu = %ContextMenu


func _ready() -> void:
	Audio.stop_music()
	_brushes = Content.all_brushes()
	_menu(%File as MenuButton, ["New", "Open", "Save", "Save As", "Exit"], _on_file)
	_menu(%Edit as MenuButton, ["Undo", "Redo"], _on_edit)
	view.map_input.connect(_on_map_input)
	view.draw_overlay.connect(_draw_overlay)
	_tree.picked.connect(select)
	(_tree.get_parent() as TabContainer).set_tab_title(0, "Scene Tree")
	_context.id_pressed.connect(_on_context)
	shell.opened.connect(_on_opened)
	palette.setup(self)
	_build_new_dialog()
	_set_hint()
	request_new.call_deferred()


## The scenario being edited (null before New or Open).
func doc_data() -> ScenarioData:
	return doc.resource as ScenarioData if doc else null


## Change the scenario with [param mutate] as one undo step named [param action_name].
func edit(action_name: String, mutate: Callable) -> void:
	var before := ScenarioEdits.snapshot(doc_data())
	mutate.call()
	_record(action_name, before)


## Add [param drawing] to the scenario as one undo step.
func add_drawing(action_name: String, drawing: ScenarioDrawing) -> void:
	var data := doc_data()
	var used: Array[String] = []
	for d in data.drawings:
		used.append(d.id)
	drawing.id = ScenarioEdits.free_id("DRAW_", used)
	edit(action_name, func() -> void: data.drawings.append(drawing))


## Use [param t] on the map (null puts the tool down).
func set_tool(t: ScenarioTool) -> void:
	if doc == null and t:
		shell.notify("Create or open a scenario first")
		t = null
	if tool:
		tool.deactivate()
	tool = t
	if tool:
		tool.finished.connect(set_tool.bind(null), CONNECT_ONE_SHOT)
	_set_hint()
	tool_changed.emit(tool)
	view.redraw_overlay()


## Select [param pick] (null: nothing).
func select(pick: ScenarioPick) -> void:
	selected = pick
	_tree.show_selected(pick)
	view.redraw_overlay()


## Place a copy of [param unit] for [param side] at [param pos_m].
func place_unit(unit: UnitData, side: Stance.Side, pos_m: Vector2) -> void:
	var data := doc_data()
	if ScenarioEdits.is_placed(data, unit.id):
		shell.notify("%s is already placed" % unit.title)
		return
	edit("Place unit", func() -> void: ScenarioEdits.add_unit(data, unit, side, pos_m))
	select(ScenarioPick.new(ScenarioPick.Kind.UNIT, data.units.size() - 1))


## Place a player slot at [param pos_m].
func place_slot(pos_m: Vector2) -> void:
	var data := doc_data()
	edit("Place slot", func() -> void: ScenarioEdits.add_slot(data, pos_m))


## Place a trigger at [param pos_m].
func place_trigger(pos_m: Vector2) -> void:
	var data := doc_data()
	edit("Place trigger", func() -> void: ScenarioEdits.add_trigger(data, pos_m))


## Add a task made by [param make] at [param pos_m] to the selected unit's plan, after the
## selected task if one is.
func place_task(make: Callable, pos_m: Vector2) -> void:
	var data := doc_data()
	var unit := -1
	var after := -1
	if selected and selected.kind == ScenarioPick.Kind.UNIT:
		unit = selected.index
	elif selected and selected.kind == ScenarioPick.Kind.TASK:
		unit = data.tasks[selected.index].unit_index
		after = selected.index
	if unit < 0:
		shell.notify("Select a unit or one of its tasks first")
		return
	var task: ScenarioTask = make.call()
	task.position_m = pos_m
	edit("Place task", func() -> void: ScenarioEdits.add_task(data, task, unit, after))
	select(ScenarioPick.new(ScenarioPick.Kind.TASK, data.tasks.size() - 1))


## Delete [param pick] (and what depends on it) as one undo step.
func delete(pick: ScenarioPick) -> void:
	var data := doc_data()
	select(null)
	edit("Delete", func() -> void: ScenarioEdits.delete(data, pick))


## Ask for a title and terrain and start a new scenario (after the unsaved check).
func request_new() -> void:
	shell.guard(_show_new_dialog)


func _record(action_name: String, before: Dictionary) -> void:
	var data := doc_data()
	var after := ScenarioEdits.snapshot(data)
	if after == before:
		return
	doc.act(
		action_name,
		ScenarioEdits.restore.bind(data, after),
		ScenarioEdits.restore.bind(data, before),
		true
	)


func _on_opened(p_doc: EditorDocument) -> void:
	_new_dialog.hide()
	set_tool(null)
	select(null)
	doc = p_doc
	var data := doc_data()
	var terrain := Content.terrain(data.terrain_id)
	if terrain == null:
		shell.notify("Terrain '%s' is missing" % data.terrain_id)
		terrain = TerrainEditor.new_terrain({})
	model = TerrainModel.new(terrain, _brushes)
	view.show_terrain(model)
	doc.changed.connect(_on_changed)
	palette.refresh()
	_on_changed()


func _on_changed() -> void:
	var data := doc_data()
	if selected and not _exists(selected):
		selected = null
	view.map.show_drawings(data.drawings)
	view.redraw_overlay()
	_tree.rebuild(data, overlay)
	_tree.show_selected(selected)
	palette.refresh()
	_history.clear()
	for name in doc.past():
		_history.add_item(name)
	for name in doc.future():
		_history.set_item_custom_fg_color(_history.add_item("↻ " + name), Color(1, 1, 1, 0.5))
	var title := data.title if data.title else "Untitled"
	(%DocTitle as Label).text = "%s%s" % [title, " *" if doc.dirty() else ""]


func _exists(pick: ScenarioPick) -> bool:
	var data := doc_data()
	var counts: Array[int] = [
		data.units.size(), data.deployment.slots.size(), data.tasks.size(), data.triggers.size()
	]
	return pick.index < counts[pick.kind]


func _draw_overlay(canvas: Control) -> void:
	if doc == null:
		return
	var mpp := view.metres_per_pixel()
	overlay.draw(canvas, doc_data(), mpp, hover, selected)
	if _link_from and tool == null:
		var from := ScenarioEdits.position_of(doc_data(), _link_from)
		canvas.draw_dashed_line(
			from,
			view.to_terrain(view.get_local_mouse_position()),
			ScenarioOverlay.LINK_COLOR,
			2 * mpp,
			8 * mpp
		)
	if tool:
		tool.draw(canvas, mpp)


func _on_map_input(event: InputEvent, pos_m: Vector2) -> void:
	if doc == null:
		return
	if event is InputEventMouseMotion:
		var ref := MapGrid.to_reference(pos_m, model.data) if model.contains(pos_m) else "-"
		_mouse.text = "(%d, %d | %s)" % [pos_m.x, pos_m.y, ref]
	if tool and tool.mouse(event, pos_m):
		return
	var data := doc_data()
	var mpp := view.metres_per_pixel()
	var mb := event as InputEventMouseButton
	if event is InputEventMouseMotion:
		hover = ScenarioOverlay.pick_at(data, pos_m, mpp)
		if _drag:
			ScenarioEdits.move(data, _drag, _clamp(pos_m))
		view.redraw_overlay()
	elif mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		var pick := ScenarioOverlay.pick_at(data, pos_m, mpp)
		if mb.double_click and pick:
			configure_requested.emit(pick)
		elif mb.ctrl_pressed and pick and pick.kind != ScenarioPick.Kind.SLOT:
			_link_from = pick
		else:
			select(pick)
			if pick:
				_drag = pick
				_drag_before = ScenarioEdits.snapshot(data)
	elif mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if _link_from:
			var to := ScenarioOverlay.pick_at(data, pos_m, mpp)
			var from := _link_from
			_link_from = null
			if to and not to.equals(from):
				var before := ScenarioEdits.snapshot(data)
				if ScenarioEdits.link(data, from, to):
					_record("Link", before)
				else:
					shell.notify("Link a trigger to a unit or a task")
		elif _drag:
			_drag = null
			_record("Move", _drag_before)
		view.redraw_overlay()
	elif mb and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		_open_context(ScenarioOverlay.pick_at(data, pos_m, mpp), mb.global_position)


func _clamp(pos_m: Vector2) -> Vector2:
	return pos_m.clamp(Vector2.ZERO, model.size_m())


func _open_context(pick: ScenarioPick, at: Vector2) -> void:
	_context_pick = pick
	_context.clear()
	if pick == null:
		_context.add_item("No actions here")
		_context.set_item_disabled(0, true)
	else:
		_context.add_item("Configure", MENU_CONFIGURE)
		_context.add_separator()
		_context.add_item("Delete", MENU_DELETE)
	_context.position = Vector2i(at)
	_context.reset_size()
	_context.popup()


func _on_context(id: int) -> void:
	if _context_pick == null:
		return
	if id == MENU_CONFIGURE:
		configure_requested.emit(_context_pick)
	elif id == MENU_DELETE:
		delete(_context_pick)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.ctrl_pressed or doc == null:
		return
	if tool and tool.key(k):
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_DELETE and selected:
		delete(selected)
		get_viewport().set_input_as_handled()


func _set_hint() -> void:
	if tool:
		_hint.text = "   ".join(tool.hints)
	else:
		_hint.text = (
			"LMB - Select / drag   Ctrl+drag - Link trigger   Dbl-click - Configure   "
			+ "Del - Delete   MMB - Pan   Wheel - Zoom"
		)


func _on_file(id: int) -> void:
	match id:
		0:
			request_new()
		1:
			shell.request_open()
		2:
			shell.save()
		3:
			shell.save_as()
		4:
			shell.request_exit()


func _on_edit(id: int) -> void:
	if doc:
		if id == 0:
			doc.history.undo()
		else:
			doc.history.redo()


static func _menu(button: MenuButton, items: Array[String], pressed: Callable) -> void:
	var popup := button.get_popup()
	for i in items.size():
		popup.add_item(items[i], i)
	popup.id_pressed.connect(pressed)


func _build_new_dialog() -> void:
	_new_dialog = WINDOW.instantiate()
	_new_dialog.visible = false
	_new_dialog.window_title = "New Scenario"
	add_child(_new_dialog)
	var grid := GridContainer.new()
	grid.columns = 2
	(_new_dialog.get_node("%Slot") as Control).add_child(grid)
	var title_label := Label.new()
	title_label.text = "Title"
	grid.add_child(title_label)
	_new_title = LineEdit.new()
	_new_title.custom_minimum_size.x = 280
	grid.add_child(_new_title)
	var terrain_label := Label.new()
	terrain_label.text = "Terrain"
	grid.add_child(terrain_label)
	_new_terrain = OptionButton.new()
	grid.add_child(_new_terrain)
	_new_dialog.ok_pressed.connect(_create_new)
	_new_dialog.cancel_pressed.connect(_new_dialog.hide)
	_new_dialog.close_pressed.connect(_new_dialog.hide)


func _show_new_dialog() -> void:
	_new_title.text = "New Scenario"
	_new_terrain.clear()
	for id in Content.ids("terrains"):
		_new_terrain.add_item(id)
	_new_dialog.popup_centered()


func _create_new() -> void:
	if _new_terrain.selected < 0:
		shell.notify("Make a terrain first")
		return
	_new_dialog.hide()
	var data := ScenarioData.new()
	data.title = _new_title.text.strip_edges()
	data.terrain_id = _new_terrain.get_item_text(_new_terrain.selected)
	shell.open_document(EditorDocument.new("scenarios", data))
