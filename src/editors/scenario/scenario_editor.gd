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

## The open document; null before New or Open.
var doc: EditorDocument
var model: TerrainModel
var tool: ScenarioTool
var selected: ScenarioPick
var hover: ScenarioPick
var overlay := ScenarioOverlay.new()
## The dialogs (configure, settings, weather, briefing, ...).
var dialogs: ScenarioDialogs
var _brushes: Dictionary[String, TerrainBrush] = {}
var _select: SelectTool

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
	shell.opened.connect(_on_opened)
	palette.setup(self)
	_select = SelectTool.new(self, _context)
	dialogs = ScenarioDialogs.new(self)
	configure_requested.connect(dialogs.configure)
	_menu(
		%Attributes as MenuButton,
		[
			"Scenario Settings",
			"Weather",
			"Briefing",
			"Custom Commands",
			"Commanders",
			"Check Scripts"
		],
		_on_attributes
	)
	(%PlayTest as Button).pressed.connect(_playtest)
	_set_hint()
	if Session.playtest_document:
		var back := Session.playtest_document
		Session.playtest_document = null
		shell.open_document.call_deferred(back)
	else:
		request_new.call_deferred()


## The scenario being edited (null before New or Open).
func doc_data() -> ScenarioData:
	return doc.resource as ScenarioData if doc else null


## Change the scenario with [param mutate] as one undo step named [param action_name].
func edit(action_name: String, mutate: Callable) -> void:
	var before := ScenarioEdits.snapshot(doc_data())
	mutate.call()
	record(action_name, before)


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


## Place an area of [param kind] for [param side]'s commander at [param pos_m].
func place_area(side: Stance.Side, kind: IntentArea.Kind, pos_m: Vector2) -> void:
	var data := doc_data()
	edit("Place area", func() -> void: ScenarioEdits.add_area(data, side, kind, pos_m))


## Place a minefield of [param side] at [param pos_m].
func place_minefield(side: Stance.Side, pos_m: Vector2) -> void:
	var data := doc_data()
	edit("Place minefield", func() -> void: ScenarioEdits.add_minefield(data, side, pos_m))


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
	shell.guard(ScenarioSettings.create.bind(self))


## Show the scenario's terrain (again, after it changed).
func show_terrain() -> void:
	var data := doc_data()
	var terrain := Content.terrain(data.terrain_id)
	if terrain == null:
		shell.notify("Terrain '%s' is missing" % data.terrain_id)
		terrain = TerrainEditor.new_terrain({})
	if model and model.data == terrain:
		return
	model = TerrainModel.new(terrain, _brushes)
	view.show_terrain(model)
	view.map.show_drawings(data.drawings)


## Record the change since [param before] (a [method ScenarioEdits.snapshot]) as one undo
## step named [param action_name]; nothing when nothing changed.
func record(action_name: String, before: Dictionary) -> void:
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
	set_tool(null)
	select(null)
	doc = p_doc
	model = null
	show_terrain()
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
	return pick.index < ScenarioEdits.count(doc_data(), pick.kind)


func _draw_overlay(canvas: Control) -> void:
	if doc == null:
		return
	var mpp := view.metres_per_pixel()
	overlay.draw(canvas, doc_data(), mpp, hover, selected)
	(tool if tool else _select).draw(canvas, mpp)


func _on_map_input(event: InputEvent, pos_m: Vector2) -> void:
	if doc == null:
		return
	if event is InputEventMouseMotion:
		var ref := MapGrid.to_reference(pos_m, model.data) if model.contains(pos_m) else "-"
		_mouse.text = "(%d, %d | %s)" % [pos_m.x, pos_m.y, ref]
	(tool if tool else _select).mouse(event, pos_m)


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
	_hint.text = "   ".join((tool if tool else _select).hints)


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


func _on_attributes(id: int) -> void:
	if doc == null:
		shell.notify("Create or open a scenario first")
		return
	match id:
		0:
			ScenarioSettings.open(self)
		1:
			dialogs.weather()
		2:
			dialogs.briefing()
		3:
			dialogs.custom_commands()
		4:
			dialogs.commanders()
		5:
			var problems := ScenarioDialogs.script_problems(doc_data())
			shell.notify("Scripts look fine" if problems.is_empty() else "\n".join(problems))


func _playtest() -> void:
	if doc == null:
		shell.notify("Create or open a scenario first")
		return
	if (
		doc_data().deployment.slots.is_empty()
		and not doc_data().units.any(func(u: PlacedUnit) -> bool: return u.playable)
	):
		shell.notify("Place a player slot or a playable unit first")
		return
	set_tool(null)
	Session.playtest(doc)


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
