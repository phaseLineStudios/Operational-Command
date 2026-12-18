class_name ScenarioPalette
extends TabContainer
## What the author places on the scenario map: units (by category, side and search) and player
## slots, tasks, triggers, and the drawing tools.

const STAMP_DIR := "res://assets/textures/stamps"
const UNIT_EDITOR := preload("res://editors/unit/unit_editor.tscn")
## Task types the author can place.
const TASKS: Array[String] = [
	"move", "defend", "wait", "patrol", "set_behaviour", "set_combat_mode"
]

var editor: ScenarioEditor
var side := Stance.Side.FRIEND
var _categories: Array[UnitCategory] = []
var _category: OptionButton
var _search: LineEdit
var _sides: Array[Button] = []
var _units: Tree
var _unit_button: Button
var _tasks: ItemList
var _triggers: ItemList
var _freehand: FreehandTool
var _stamp: StampTool
var _stamps: ItemList
var _draw_buttons: Array[Button] = []
var _lists: Array[ItemList] = []


## Build the tabs for [param p_editor].
func setup(p_editor: ScenarioEditor) -> void:
	editor = p_editor
	_freehand = FreehandTool.new(editor)
	_stamp = StampTool.new(editor)
	_build_units()
	_build_tasks()
	_build_triggers()
	_build_intent()
	_build_draw()
	editor.tool_changed.connect(_on_tool_changed)


## Rebuild the unit list (placed units leave it).
func refresh() -> void:
	_units.clear()
	var root := _units.create_item()
	var query := _search.text.strip_edges().to_lower()
	if query == "" or "playable slot".contains(query):
		var group := _group(root, "PLAYABLE")
		var slot := _units.create_item(group)
		slot.set_text(0, "Player Slot")
		slot.set_icon(0, ScenarioOverlay.SLOT_ICON)
		slot.set_icon_max_width(0, 28)
		slot.set_metadata(0, "slot")
	if _category.selected < 0:
		return
	var category := _categories[_category.selected]
	var data := editor.doc_data()
	var roles: Dictionary[String, TreeItem] = {}
	for u in Content.all_units():
		if u.category_id != category.id or (data and ScenarioEdits.is_placed(data, u.id)):
			continue
		if query and not (u.title.to_lower().contains(query) or u.id.contains(query)):
			continue
		if not roles.has(u.role):
			roles[u.role] = _group(root, u.role)
		var item := _units.create_item(roles[u.role])
		item.set_text(0, u.title)
		item.set_icon(0, MilSymbol.for_unit(u, side).texture(48))
		item.set_icon_max_width(0, 32)
		item.set_metadata(0, u.id)


func _group(root: TreeItem, title: String) -> TreeItem:
	var item := _units.create_item(root)
	item.set_text(0, title)
	item.set_selectable(0, false)
	return item


func _tab(title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = title
	add_child(box)
	return box


func _build_units() -> void:
	var box := _tab("Units")
	_category = OptionButton.new()
	_categories = Content.all_unit_categories()
	for c in _categories:
		_category.add_icon_item(Paths.texture(c.editor_icon_path), c.title)
	_category.item_selected.connect(refresh.unbind(1))
	box.add_child(_category)
	_search = LineEdit.new()
	_search.placeholder_text = "Search"
	_search.text_changed.connect(refresh.unbind(1))
	box.add_child(_search)
	var row := HBoxContainer.new()
	var group := ButtonGroup.new()
	for s: Stance.Side in [Stance.Side.FRIEND, Stance.Side.ENEMY]:
		var b := Button.new()
		b.text = "Friend" if s == Stance.Side.FRIEND else "Enemy"
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = s == side
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_side.bind(s))
		row.add_child(b)
		_sides.append(b)
	box.add_child(row)
	_units = Tree.new()
	_units.hide_root = true
	_units.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_units.item_selected.connect(_on_unit_picked)
	box.add_child(_units)
	_unit_button = Button.new()
	_unit_button.text = "New Unit"
	EditorIcons.decorate(_unit_button)
	_unit_button.pressed.connect(_open_unit_editor)
	box.add_child(_unit_button)


func _set_side(s: Stance.Side) -> void:
	side = s
	refresh()


func _on_unit_picked() -> void:
	var item := _units.get_selected()
	var meta: String = item.get_metadata(0) if item else ""
	_unit_button.text = "Edit Unit" if meta and meta != "slot" else "New Unit"
	EditorIcons.decorate(_unit_button)
	if meta == "slot":
		var place := func(pos_m: Vector2) -> void: editor.place_slot(pos_m)
		editor.set_tool(PlacingTool.new(editor, place, ScenarioOverlay.SLOT_ICON))
	elif meta:
		var unit := Content.unit(meta)
		var place_side := side
		var place := func(pos_m: Vector2) -> void: editor.place_unit(unit, place_side, pos_m)
		var ghost := MilSymbol.for_unit(unit, side).texture(64)
		editor.set_tool(PlacingTool.new(editor, place, ghost, true))


## The unit editor over the scenario editor, on the unit picked in the list (or a new one).
func _open_unit_editor() -> void:
	var item := _units.get_selected()
	var meta: String = item.get_metadata(0) if item else ""
	editor.set_tool(null)
	var unit_editor: UnitEditor = UNIT_EDITOR.instantiate()
	unit_editor.embedded = true
	unit_editor.start_with(Content.unit(meta) if meta and meta != "slot" else null)
	unit_editor.closed.connect(
		func() -> void:
			editor.overlay.forget_symbols()
			editor.view.redraw_overlay()
			refresh()
	)
	editor.add_child(unit_editor)


func _build_tasks() -> void:
	var box := _tab("Tasks")
	var help := Label.new()
	help.text = "Select a unit, then place tasks for it."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(help)
	_tasks = ItemList.new()
	_tasks.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tasks.fixed_icon_size = Vector2i(24, 24)
	for type in TASKS:
		_tasks.add_item(type.capitalize(), ScenarioOverlay.task_icon(type))
	_tasks.item_selected.connect(_on_task_picked)
	box.add_child(_tasks)


func _on_task_picked(i: int) -> void:
	var type := TASKS[i]
	var make := func() -> ScenarioTask: return ScenarioTask.create(type)
	var place := func(pos_m: Vector2) -> void: editor.place_task(make, pos_m)
	editor.set_tool(PlacingTool.new(editor, place, ScenarioOverlay.task_icon(type)))


func _build_triggers() -> void:
	var box := _tab("Triggers")
	_triggers = ItemList.new()
	_triggers.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_triggers.fixed_icon_size = Vector2i(24, 24)
	_triggers.add_item("Trigger", ScenarioOverlay.TRIGGER_ICON)
	_triggers.item_selected.connect(_on_trigger_picked.unbind(1))
	box.add_child(_triggers)


func _on_trigger_picked() -> void:
	var place := func(pos_m: Vector2) -> void: editor.place_trigger(pos_m)
	editor.set_tool(PlacingTool.new(editor, place, ScenarioOverlay.TRIGGER_ICON))


func _build_intent() -> void:
	var box := _tab("Intent")
	var help := Label.new()
	help.text = "Areas tell a side's commander where to hold, take or fall back to."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(help)
	var side_pick := OptionButton.new()
	side_pick.add_item("Enemy commander", Stance.Side.ENEMY)
	side_pick.add_item("Friendly commander", Stance.Side.FRIEND)
	box.add_child(side_pick)
	var list := ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(16, 16)
	for k: String in IntentArea.Kind.keys():
		var text := "%s area" % k.capitalize()
		list.add_item(text, EditorIcons.for_text(text))
	list.add_item("Minefield", EditorIcons.for_text("Minefield"))
	list.item_selected.connect(
		func(i: int) -> void:
			var s: Stance.Side = side_pick.get_selected_id() as Stance.Side
			var place: Callable
			if i < IntentArea.Kind.size():
				place = func(pos_m: Vector2) -> void:
					editor.place_area(s, i as IntentArea.Kind, pos_m)
			else:
				place = func(pos_m: Vector2) -> void: editor.place_minefield(s, pos_m)
			editor.set_tool(PlacingTool.new(editor, place, null))
	)
	box.add_child(list)
	_lists.append(list)


func _build_draw() -> void:
	var box := _tab("Draw")
	var bar := HBoxContainer.new()
	var tools: Array[ScenarioTool] = [_freehand, _stamp, EraserTool.new(editor)]
	var names: Array[String] = ["Freehand", "Stamp", "Eraser"]
	for i in tools.size():
		var b := Button.new()
		b.text = names[i]
		EditorIcons.decorate(b)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := tools[i]
		b.toggled.connect(func(on: bool) -> void: editor.set_tool(t if on else null))
		bar.add_child(b)
		_draw_buttons.append(b)
	box.add_child(bar)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	_field(grid, "Pen colour", _color(Color.BLACK, func(c: Color) -> void: _freehand.color = c))
	_field(grid, "Pen width", _spin(1, 20, 1, 3, func(v: float) -> void: _freehand.width_px = v))
	_field(
		grid, "Pen opacity", _spin(0.1, 1, 0.05, 1, func(v: float) -> void: _freehand.opacity = v)
	)
	_field(grid, "Stamp colour", _color(Color.WHITE, func(c: Color) -> void: _stamp.color = c))
	_field(grid, "Stamp scale", _spin(0.05, 10, 0.05, 1, func(v: float) -> void: _stamp.scale = v))
	_field(
		grid,
		"Stamp rotation",
		_spin(-360, 360, 1, 0, func(v: float) -> void: _stamp.rotation_deg = v)
	)
	_field(
		grid, "Stamp opacity", _spin(0.1, 1, 0.05, 1, func(v: float) -> void: _stamp.opacity = v)
	)
	var label := LineEdit.new()
	label.text_changed.connect(func(t: String) -> void: _stamp.label = t)
	_field(grid, "Stamp label", label)
	_stamps = ItemList.new()
	_stamps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stamps.fixed_icon_size = Vector2i(32, 32)
	_stamps.item_selected.connect(
		func(i: int) -> void: _stamp.texture_path = _stamps.get_item_metadata(i)
	)
	box.add_child(_stamps)
	for file in ResourceLoader.list_directory(STAMP_DIR):
		if file.get_extension() in ["png", "webp", "jpg"]:
			_add_stamp(STAMP_DIR.path_join(file))
	var load_button := Button.new()
	load_button.text = "Load Texture"
	load_button.pressed.connect(_pick_stamp_file)
	box.add_child(load_button)


func _add_stamp(path: String) -> void:
	var tex: Texture2D = load(path)
	if tex:
		var i := _stamps.add_item(path.get_file().get_basename(), tex)
		_stamps.set_item_metadata(i, path)


func _pick_stamp_file() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_RESOURCES
	dialog.filters = PackedStringArray(["*.png,*.webp,*.jpg ; Images"])
	dialog.file_selected.connect(_add_stamp)
	dialog.file_selected.connect(dialog.queue_free.unbind(1))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered_ratio(0.6)


static func _field(grid: GridContainer, text: String, field: Control) -> void:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(field)


static func _color(value: Color, changed: Callable) -> ColorPickerButton:
	var b := ColorPickerButton.new()
	b.color = value
	b.color_changed.connect(changed)
	return b


static func _spin(lo: float, hi: float, step: float, value: float, changed: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.value_changed.connect(changed)
	return s


func _on_tool_changed(t: ScenarioTool) -> void:
	if t == null:
		_units.deselect_all()
		_unit_button.text = "New Unit"
		EditorIcons.decorate(_unit_button)
		_tasks.deselect_all()
		_triggers.deselect_all()
		for list in _lists:
			list.deselect_all()
	var tools: Array[ScenarioTool] = [_freehand, _stamp]
	for i in _draw_buttons.size():
		var b := _draw_buttons[i]
		var on := t != null and i < tools.size() and t == tools[i]
		if i == 2:
			on = t is EraserTool
		b.set_pressed_no_signal(on)
