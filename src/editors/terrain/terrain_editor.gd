class_name TerrainEditor
extends Control
## The terrain editor: paint elevation, draw areas and lines, place symbols and labels on a map,
## with undo / redo, terrain settings and the usual file handling (see [EditorShell]).

## The open document and the terrain in it.
var doc: EditorDocument
var data: TerrainData
var model: TerrainModel
var brushes: Dictionary[String, TerrainBrush] = {}
var tools: Array[TerrainTool] = []
## The tool in use; null for none.
var active: TerrainTool
## The terrain settings and New Terrain form.
var settings: TerrainSettings
## Movement profile the nav map shows (View menu); -1 when it is off.
var nav_profile := -1
var _refresh_pending := false
# Map layers a drag changed (redrawn alone); empty with a refresh pending: all of them.
var _refresh_only: Array[StringName] = []
var _view_menu := MenuButton.new()

@onready var shell: EditorShell = $Shell
@onready var view: EditorMapView = %MapView
@onready var _tool_buttons: Container = %Tools
@onready var _options: Container = %ToolOptions
@onready var _info: RichTextLabel = %Info
@onready var _history: ItemList = %History
@onready var _hint: Label = %ToolHint
@onready var _mouse: Label = %MousePosition


func _ready() -> void:
	Audio.stop_music()
	brushes = Content.all_brushes()
	tools = [
		TerrainSelectTool.new(self),
		ElevationTool.new(self),
		PolylineTool.new(self, true),
		PolylineTool.new(self, false),
		PointTool.new(self),
		LabelTool.new(self),
	]
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for t in tools:
		var b := Button.new()
		b.icon = t.icon
		b.text = t.title
		b.theme_type_variation = &"ToolButton"
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_group = group
		b.toggled.connect(func(on: bool) -> void: select(t if on else null))
		_tool_buttons.add_child(b)
	EditorIcons.menu(
		%File as MenuButton,
		["New", "Import Real Terrain...", "Open", "Save", "Save As", "Exit"],
		_on_file
	)
	EditorIcons.menu(%Edit as MenuButton, ["Terrain Settings", "Undo", "Redo"], _on_edit)
	_add_view_menu()
	view.map_input.connect(_on_map_input)
	view.draw_overlay.connect(_draw_tool)
	settings = TerrainSettings.new(self)
	shell.opened.connect(_on_opened)
	shell.open_document(EditorDocument.new("terrains", new_terrain({})))


## A new terrain with [param settings] (property -> value) and a flat heightmap.
static func new_terrain(settings: Dictionary) -> TerrainData:
	var d := TerrainData.new()
	d.name = "New Terrain"
	for key: String in settings:
		d.set(key, settings[key])
	d.fit_elevation()
	return d


## Use [param tool] (null puts the tool down).
func select(tool: TerrainTool) -> void:
	if active:
		active.deactivate()
	active = tool
	rebuild_options()
	view.redraw_overlay()


## Build the active tool's options and hints again (its state changed, e.g. a new selection).
func rebuild_options() -> void:
	for c in _options.get_children():
		c.queue_free()
	if active:
		active.build_options(_options)
	_hint.text = "   ".join(active.hints) if active else "MMB drag - Pan   Wheel - Zoom"
	show_info()


## Show the active tool's info.
func show_info() -> void:
	_info.text = active.info() if active else "Pick a tool."


## The feature with [param id] in [param list], or null.
static func find_feature(list: Array, id: int) -> Resource:
	for f: Resource in list:
		if f.get("id") == id:
			return f
	return null


## A free id for a new feature of [param list].
static func next_feature_id(list: Array) -> int:
	var top := 0
	for f: Resource in list:
		var id: int = f.get("id")
		top = maxi(top, id)
	return top + 1


## Show the nav map for [param profile] (a [enum Mobility.Profile]; -1 hides it): where units
## of that kind can go (red is blocked) and how slow it is (darker is quicker).
func show_nav(profile: int) -> void:
	nav_profile = profile
	var popup := _view_menu.get_popup()
	for i in popup.item_count:
		popup.set_item_checked(i, popup.get_item_id(i) == profile + 1)
	_show_nav()
	view.refresh()


func _show_nav() -> void:
	var grid: PathGrid = null
	if nav_profile >= 0 and model:
		grid = PathGrid.new(model, nav_profile as Mobility.Profile, PathGrid.Route.SHORTEST)
	view.map.show_path_grid(grid)


func _add_view_menu() -> void:
	_view_menu.text = "View"
	_view_menu.flat = false
	(%Edit as Node).add_sibling(_view_menu)
	var popup := _view_menu.get_popup()
	popup.add_radio_check_item("Nav Map: Off", 0)
	for name: String in Mobility.Profile.keys():
		popup.add_radio_check_item("Nav Map: %s" % name.capitalize(), popup.item_count)
	popup.set_item_checked(0, true)
	popup.id_pressed.connect(func(id: int) -> void: show_nav(id - 1))


## [param pos_m] moved onto the terrain.
func terrain_clamp(pos_m: Vector2) -> Vector2:
	return pos_m.clamp(Vector2.ZERO, Vector2(data.width_m, data.height_m))


## Record [param action_name]: in [param list], [param before] becomes [param after] (matched by
## id; null [param before] adds, null [param after] deletes). [param done] when already made.
## With [param merge] it joins a change of the same name right before it (a field being typed).
func change_feature(
	action_name: String,
	list: Array,
	before: Resource,
	after: Resource,
	done := false,
	merge := false
) -> void:
	doc.act(
		action_name, _put.bind(list, before, after), _put.bind(list, after, before), done, merge
	)


## Record many changes as one step: each of [param befores] becomes the [param afters] entry
## at the same index (null adds or deletes, as in [method change_feature]); each feature goes
## to the list of its kind ([method list_of]).
func change_features(action_name: String, befores: Array, afters: Array, done := false) -> void:
	doc.act(action_name, _put_all.bind(befores, afters), _put_all.bind(afters, befores), done)


## The list of [member data] that features like [param f] live in.
func list_of(f: Resource) -> Array:
	if f is TerrainPoint:
		return data.points
	if f is TerrainLine:
		return data.lines
	if f is TerrainLabel:
		return data.labels
	return data.surfaces


## Redraw the map at the end of this frame (many changes in one frame redraw once). While a
## drag goes on, a tool names the one map [param layer] it changes (e.g. Contours) and only that
## redraws; the full redraw follows when the change is recorded.
func refresh_soon(layer: StringName = &"") -> void:
	if layer == &"":
		_refresh_only.clear()
	elif not _refresh_pending or not _refresh_only.is_empty():
		if layer not in _refresh_only:
			_refresh_only.append(layer)
	_refresh_pending = true


func _process(_delta: float) -> void:
	if _refresh_pending:
		_refresh_pending = false
		model.refresh()
		if _refresh_only.is_empty():
			_show_nav()
		view.refresh(_refresh_only)
		_refresh_only = []


func _put(list: Array, old: Resource, new: Resource) -> void:
	var id: int = (new if new else old).get("id")
	var at := list.find(find_feature(list, id))
	if new == null:
		if at >= 0:
			list.remove_at(at)
	elif at < 0:
		list.append(new)
	else:
		list[at] = new


# Every list once, whatever the number of changes (deleting thousands of buildings stays quick).
# Grouped by the features' kind (their script): arrays as keys compare by contents, so two
# empty lists would be one key.
func _put_all(olds: Array, news: Array) -> void:
	var by_kind := {}
	var lists := {}
	for i in olds.size():
		var any: Resource = olds[i] if olds[i] else news[i]
		var kind: Script = any.get_script()
		if not by_kind.has(kind):
			by_kind[kind] = {}
			lists[kind] = list_of(any)
		var id: int = any.get("id")
		by_kind[kind][id] = news[i]
	for kind: Script in by_kind:
		var list: Array = lists[kind]
		var swap: Dictionary = by_kind[kind]
		var kept := []
		for f: Resource in list:
			var id: int = f.get("id")
			if not swap.has(id):
				kept.append(f)
			elif swap[id]:
				kept.append(swap[id])
			swap.erase(id)
		for id: int in swap:
			if swap[id]:
				kept.append(swap[id])
		list.assign(kept)


func _on_opened(p_doc: EditorDocument) -> void:
	select(null)
	for b: Button in _tool_buttons.get_children():
		b.set_pressed_no_signal(false)
	doc = p_doc
	data = doc.resource
	data.fit_elevation()
	model = TerrainModel.new(data, brushes)
	view.show_terrain(model)
	doc.changed.connect(_on_changed)
	_on_changed()


func _on_changed() -> void:
	refresh_soon()
	_history.clear()
	for name in doc.past():
		_history.add_item(name)
	if _history.item_count > 0:
		_history.select(_history.item_count - 1)
	for name in doc.future():
		_history.set_item_custom_fg_color(_history.add_item("↻ " + name), Color(1, 1, 1, 0.5))
	var title := data.id if data.id else "new terrain"
	(%DocTitle as Label).text = "%s%s" % [title, " *" if doc.dirty() else ""]


func _on_map_input(event: InputEvent, pos_m: Vector2) -> void:
	if event is InputEventMouseMotion and data:
		var ref := MapGrid.to_reference(pos_m, data) if model.contains(pos_m) else "-"
		_mouse.text = "(%d, %d | %s)" % [pos_m.x, pos_m.y, ref]
	if active:
		active.mouse(event, pos_m)


func _draw_tool(canvas: Control) -> void:
	if active:
		active.draw(canvas)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.ctrl_pressed and active and active.key(k):
		get_viewport().set_input_as_handled()


func _on_file(id: int) -> void:
	match id:
		0:
			shell.guard(settings.open.bind(true))
		1:
			shell.guard(TerrainImportDialog.open.bind(self))
		2:
			shell.request_open()
		3:
			shell.save()
		4:
			shell.save_as()
		5:
			shell.request_exit()


func _on_edit(id: int) -> void:
	match id:
		0:
			settings.open(false)
		1:
			doc.history.undo()
		2:
			doc.history.redo()
