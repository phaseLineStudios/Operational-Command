class_name TerrainEditor
extends Control
## The terrain editor: paint elevation, draw areas and lines, place symbols and labels on a map,
## with undo / redo, terrain settings and the usual file handling (see [EditorShell]).

## Terrain settings the form edits: property, label, and [min, max] (and a step) for numbers.
const SETTINGS: Array[Array] = [
	["name", "Name", []],
	["width_m", "Width (m)", [TerrainData.MIN_SIDE_M, TerrainData.MAX_SIDE_M, 100]],
	["height_m", "Height (m)", [TerrainData.MIN_SIDE_M, TerrainData.MAX_SIDE_M, 100]],
	["grid_start_x", "Grid start X", [0, 999]],
	["grid_start_y", "Grid start Y", [0, 999]],
	["base_elevation_m", "Base elevation (m)", [-500, 5000]],
	["contour_interval_m", "Contour interval (m)", [1, 100]],
	["country", "Country", []],
	["map_scale", "Map scale", []],
	["edition", "Edition", []],
	["series", "Series", []],
	["sheet", "Sheet", []],
	["latitude", "Latitude, top (deg N)", [-80, 84, 0.0001]],
	["longitude", "Longitude, left (deg E)", [-180, 180, 0.0001]],
	["grid_zone", "Grid zone", []],
	["grid_square", "100 km square", []],
	["gm_angle_mils", "G-M angle (mils, east +)", [-400, 400]],
	["datum", "Datum", []],
	["ellipsoid", "Ellipsoid", []],
	["adjoining_sheets", "Adjoining sheets (NW..SE, 8, commas)", []],
]
const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")

## The open document and the terrain in it.
var doc: EditorDocument
var data: TerrainData
var model: TerrainModel
var brushes: Dictionary[String, TerrainBrush] = {}
var tools: Array[TerrainTool] = []
## The tool in use; null for none.
var active: TerrainTool
var _refresh_pending := false
# Map layers a drag changed (redrawn alone); empty with a refresh pending: all of them.
var _refresh_only: Array[StringName] = []
var _settings: OCMenuWindow
var _fields: Dictionary[String, Control] = {}
var _creating := false
# Under the settings form: what is wrong with the size, if anything.
var _shape_note := Label.new()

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
	_menu(
		%File as MenuButton,
		["New", "Import Real Terrain...", "Open", "Save", "Save As", "Exit"],
		_on_file
	)
	_menu(%Edit as MenuButton, ["Terrain Settings", "Undo", "Redo"], _on_edit)
	view.map_input.connect(_on_map_input)
	view.draw_overlay.connect(_draw_tool)
	_build_settings()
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
	for c in _options.get_children():
		c.queue_free()
	if tool:
		tool.build_options(_options)
	_hint.text = "   ".join(tool.hints) if tool else "MMB drag - Pan   Wheel - Zoom"
	show_info()
	view.redraw_overlay()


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


## [param pos_m] moved onto the terrain.
func terrain_clamp(pos_m: Vector2) -> Vector2:
	return pos_m.clamp(Vector2.ZERO, Vector2(data.width_m, data.height_m))


## Record [param action_name]: in [param list], [param before] becomes [param after] (matched by
## id; null [param before] adds, null [param after] deletes). [param done] when already made.
func change_feature(
	action_name: String, list: Array, before: Resource, after: Resource, done := false
) -> void:
	doc.act(action_name, _put.bind(list, before, after), _put.bind(list, after, before), done)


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
			shell.guard(_open_settings.bind(true))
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
			_open_settings(false)
		1:
			doc.history.undo()
		2:
			doc.history.redo()


static func _menu(button: MenuButton, items: Array[String], pressed: Callable) -> void:
	var popup := button.get_popup()
	for i in items.size():
		popup.add_item(items[i], i)
	popup.id_pressed.connect(pressed)


func _build_settings() -> void:
	_settings = WINDOW.instantiate()
	_settings.visible = false
	add_child(_settings)
	var grid := GridContainer.new()
	grid.columns = 2
	(_settings.get_node("%Slot") as Control).add_child(grid)
	for row in SETTINGS:
		var label := Label.new()
		label.text = row[1]
		grid.add_child(label)
		var limits: Array = row[2]
		var field: Control
		if limits.is_empty():
			field = LineEdit.new()
		else:
			var spin := SpinBox.new()
			spin.min_value = limits[0]
			spin.max_value = limits[1]
			if limits.size() > 2:
				spin.step = limits[2]
			field = spin
		field.custom_minimum_size.x = 240
		grid.add_child(field)
		_fields[row[0]] = field
	_shape_note.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	_shape_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(_settings.get_node("%Slot") as Control).add_child(_shape_note)
	for key: String in ["width_m", "height_m"]:
		(_fields[key] as SpinBox).value_changed.connect(_check_shape.unbind(1))
	_settings.ok_pressed.connect(_apply_settings)
	_settings.cancel_pressed.connect(_settings.hide)
	_settings.close_pressed.connect(_settings.hide)


func _open_settings(creating: bool) -> void:
	_creating = creating
	_settings.window_title = "New Terrain" if creating else "Terrain Settings"
	var source := TerrainData.new() if creating else data
	if creating:
		source.name = "New Terrain"
	for key in _fields:
		var field := _fields[key]
		if field is SpinBox:
			(field as SpinBox).value = source.get(key)
		else:
			(field as LineEdit).text = source.get(key)
	_check_shape()
	_settings.popup_centered()


# Say what is wrong with the size in the form, and allow OK only when nothing is.
func _check_shape() -> void:
	var problem := TerrainData.shape_problem(
		roundi((_fields["width_m"] as SpinBox).value),
		roundi((_fields["height_m"] as SpinBox).value)
	)
	_shape_note.text = problem
	_shape_note.visible = problem != ""
	(_settings.get_node("%OkButton") as Button).disabled = problem != ""


func _form_values() -> Dictionary:
	var out := {}
	var kinds := TerrainData.new()  # which numbers are whole
	for key in _fields:
		var field := _fields[key]
		if field is SpinBox:
			var value := (field as SpinBox).value
			out[key] = value if kinds.get(key) is float else value as int
		else:
			out[key] = (field as LineEdit).text
	return out


func _apply_settings() -> void:
	if (_settings.get_node("%OkButton") as Button).disabled:
		return
	_settings.hide()
	var values := _form_values()
	if _creating:
		shell.open_document(EditorDocument.new("terrains", new_terrain(values)))
		return
	var before := _snapshot()
	_restore(values)
	doc.act("Terrain settings", _restore.bind(_snapshot()), _restore.bind(before), true)


func _snapshot() -> Dictionary:
	var out := {"elevation": data.elevation.duplicate()}
	for key in _fields:
		out[key] = data.get(key)
	return out


func _restore(values: Dictionary) -> void:
	for key: String in values:
		if key == "elevation":
			continue
		data.set(key, values[key])
	data.fit_elevation()
	if values.has("elevation"):
		var img: Image = values["elevation"]
		data.elevation.copy_from(img)
	model.refresh()
	view.show_terrain(model)
