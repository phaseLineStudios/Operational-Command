class_name CampaignEditor
extends Control
## The campaign editor: make and delete campaigns, set their details, put missions in order, pin
## them on the campaign map, and set each mission's intro video and subtitles. Saving the
## campaign also saves the missions changed here. Every change can be undone.

const DETAILS: Array[String] = ["title", "blurb", "description", "preview_path", "scenario_bg_path"]
## Details rarely changed, in a folded section.
const ADVANCED: Array[String] = ["order"]
const CONFIRMATION := preload("res://ui/controls/oc_menu_confirmation.tscn")

## The open document (a [CampaignData]).
var doc: EditorDocument
## The missions loaded so far by id (copies to edit; saved with the campaign).
var missions: Dictionary[String, ScenarioData] = {}
## The mission picked; "" for none.
var selected := ""
var _campaigns := ItemList.new()
var _details := PropertyForm.new()
var _advanced := PropertyForm.new()
var _mission_list := ItemList.new()
var _addable := OptionButton.new()
var _board := PinBoard.new()
var _mission_box := VBoxContainer.new()
var _mission_form := PropertyForm.new()
var _cue_count := Label.new()
var _ask: OCMenuConfirmation

@onready var shell: EditorShell = $Shell


func _ready() -> void:
	Audio.stop_music()
	_build()
	shell.opened.connect(_on_opened)
	shell.saved.connect(_save_missions)
	shell.open_document(EditorDocument.new("campaigns", new_campaign()))


## A new campaign with the defaults.
static func new_campaign() -> CampaignData:
	var c := CampaignData.new()
	c.title = "New Campaign"
	return c


## The campaign being edited.
func campaign() -> CampaignData:
	return doc.resource as CampaignData


## Change the campaign or its missions with [param mutate] as one undo step.
func edit(action_name: String, mutate: Callable, merge := false) -> void:
	var before := _snapshot()
	mutate.call()
	var after := _snapshot()
	if before != after:
		doc.act(action_name, _restore.bind(after), _restore.bind(before), true, merge)


## Add the mission [param id] to the end of the campaign.
func add_mission(id: String) -> void:
	if id in campaign().scenario_ids or _mission(id) == null:
		return
	edit("Add mission", func() -> void: campaign().scenario_ids.append(id))


## Move mission [param index] by [param step] (-1 up, 1 down).
func move_mission(index: int, step: int) -> void:
	var ids := campaign().scenario_ids
	var to := index + step
	if index < 0 or to < 0 or to >= ids.size():
		return
	edit(
		"Reorder missions",
		func() -> void:
			var id := ids[index]
			ids.remove_at(index)
			ids.insert(to, id)
	)
	_mission_list.select(to)


## Take mission [param index] out of the campaign (the scenario itself stays).
func remove_mission(index: int) -> void:
	if index >= 0:
		edit("Remove mission", func() -> void: campaign().scenario_ids.remove_at(index))


## Pin mission [param id] at [param pos] (0–1 of the campaign map).
func pin(id: String, pos: Vector2) -> void:
	edit("Move pin", func() -> void: _mission(id).map_position = pos)


func _mission(id: String) -> ScenarioData:
	if not missions.has(id):
		var s := Content.fresh("scenarios", id) as ScenarioData
		if s == null:
			return null
		missions[id] = s
	return missions[id]


func _snapshot() -> Dictionary:
	var out := {"campaign": campaign().to_dict()}
	for id in missions:
		out[id] = missions[id].to_dict()
	return out


func _restore(state: Dictionary) -> void:
	var campaign_state: Dictionary = state["campaign"]
	var fresh := CampaignData.from_dict(DictReader.new(campaign_state.duplicate(true)))
	var c := campaign()
	EditorDocument.copy_stored(fresh, c)
	for id in missions:
		if state.has(id):
			var mission_state: Dictionary = state[id]
			ScenarioEdits.restore(missions[id], mission_state)
	_show()


func _save_missions(_doc: EditorDocument) -> void:
	for id in campaign().scenario_ids:
		var s := missions.get(id) as ScenarioData
		var stored := Content.fresh("scenarios", id) as ScenarioData
		if s and (stored == null or s.to_dict() != stored.to_dict()):
			Content.save("scenarios", s)


func _on_opened(p_doc: EditorDocument) -> void:
	doc = p_doc
	missions.clear()
	selected = ""
	doc.changed.connect(_on_changed)
	_show()
	_on_changed()


func _on_changed() -> void:
	var title := campaign().id if campaign().id else "new campaign"
	(%DocTitle as Label).text = "%s%s" % [title, " *" if doc.dirty() else ""]
	_campaigns.clear()
	for id in Content.ids("campaigns"):
		_campaigns.add_item(id, EditorIcons.named("flag"))


## Show the campaign and the picked mission.
func _show() -> void:
	var c := campaign()
	_details.build(c, DETAILS)
	_advanced.build(c, ADVANCED)
	_mission_list.clear()
	for id in c.scenario_ids:
		var s := _mission(id)
		_mission_list.add_item(s.title if s else "%s (missing)" % id, EditorIcons.named("map-pin"))
	_addable.clear()
	for id in Content.ids("scenarios"):
		if not id in c.scenario_ids:
			_addable.add_icon_item(EditorIcons.named("map-pin"), id)
	_show_board()
	if _board.selected >= 0:
		_mission_list.select(_board.selected)
	_show_mission()


## The campaign map with a pin per mission (a missing mission gets none).
func _show_board() -> void:
	var c := campaign()
	var pins: Array[Vector2] = []
	var titles: Array[String] = []
	for id in c.scenario_ids:
		var s := _mission(id)
		pins.append(s.map_position if s else Vector2(-1, -1))
		titles.append(s.title if s else id)
	_board.selected = c.scenario_ids.find(selected)
	_board.show_pins(Paths.texture(c.scenario_bg_path), pins, titles)


func _show_mission() -> void:
	var s: ScenarioData = missions.get(selected) if selected in campaign().scenario_ids else null
	_mission_box.visible = s != null
	if s == null:
		return
	_mission_form.build(s, ["video_path"])
	_cue_count.text = "%d subtitle cues" % s.subtitles.size()


func _pick_mission(index: int) -> void:
	selected = campaign().scenario_ids[index] if index >= 0 else ""
	_board.selected = index
	_mission_list.select(index)
	_show_mission()


## Time the picked mission's subtitles against its intro video; OK keeps them as one undo step.
func time_subtitles() -> void:
	var s := missions[selected]
	var timer := SubtitleTimer.new()
	timer.setup(s.video_path, s.subtitles)
	var dialog := FormDialog.new(
		self,
		"Subtitles: %s" % s.title,
		func(_form: PropertyForm) -> bool:
			edit("Edit subtitles", func() -> void: s.subtitles.assign(timer.cues))
			_show_mission()
			return true
	)
	dialog.scroll.custom_minimum_size = Vector2(680, 720)
	dialog.box.add_child(timer)
	dialog.show()


func _on_detail(prop: String, form: PropertyForm) -> void:
	var c := campaign()
	edit("Edit %s" % FieldTexts.label(c, prop), func() -> void: c.set(prop, form.value(prop)), true)
	if prop == "scenario_bg_path":
		_show_board()


func _on_mission_field(prop: String) -> void:
	var s := missions[selected]
	edit(
		"Edit %s" % FieldTexts.label(s, prop),
		func() -> void: s.set(prop, _mission_form.value(prop)),
		true
	)
	_show_board()


func _open_campaign(index: int) -> void:
	var id := _campaigns.get_item_text(index)
	shell.guard(
		func() -> void:
			var c := Content.fresh("campaigns", id)
			if c:
				shell.open_document(EditorDocument.new("campaigns", c, true))
	)


func _delete_campaign() -> void:
	var id := campaign().id
	if not doc.saved_before:
		shell.notify("This campaign was never saved")
		return
	_ask.description = "Delete the campaign '%s'? Its missions stay." % id
	_ask.popup_centered()


func _confirm_delete() -> void:
	_ask.hide()
	var id := campaign().id
	if Content.delete("campaigns", id) != OK:
		shell.notify("Cannot delete '%s' (shipped with the game?)" % id)
		return
	shell.notify("Deleted %s" % id)
	shell.open_document(EditorDocument.new("campaigns", new_campaign()))


func _open_in_scenario_editor() -> void:
	var id := selected
	shell.guard(
		func() -> void:
			Session.scenario_document = EditorDocument.new(
				"scenarios", Content.fresh("scenarios", id), true
			)
			Session.goto(Session.Screen.SCENARIO_EDITOR)
	)


func _build() -> void:
	EditorIcons.menu(%File as MenuButton, ["New", "Save", "Save As", "Exit"], _on_file)
	var left := %Left as VBoxContainer
	_label(left, "Campaigns")
	_campaigns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_campaigns.fixed_icon_size = Vector2i(16, 16)
	_campaigns.item_activated.connect(_open_campaign)
	left.add_child(_campaigns)
	_button(left, "New Campaign", _on_file.bind(0))
	_button(left, "Delete Campaign", _delete_campaign)
	var middle := %Middle as VBoxContainer
	_label(middle, "Campaign")
	_details.changed.connect(_on_detail.bind(_details))
	middle.add_child(_details)
	var more := FoldSection.add(middle, "Advanced", false)
	_advanced.changed.connect(_on_detail.bind(_advanced))
	more.body.add_child(_advanced)
	_label(middle, "Missions, in order")
	_mission_list.custom_minimum_size.y = 200
	_mission_list.fixed_icon_size = Vector2i(16, 16)
	_mission_list.item_selected.connect(_pick_mission)
	middle.add_child(_mission_list)
	var row := HBoxContainer.new()
	_button(row, "Up", func() -> void: move_mission(_picked(), -1))
	_button(row, "Down", func() -> void: move_mission(_picked(), 1))
	_button(row, "Remove", func() -> void: remove_mission(_picked()))
	middle.add_child(row)
	var add_row := HBoxContainer.new()
	_addable.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_row.add_child(_addable)
	_button(
		add_row,
		"Add Mission",
		func() -> void:
			if _addable.selected >= 0:
				add_mission(_addable.get_item_text(_addable.selected))
	)
	middle.add_child(add_row)
	var right := %Right as VBoxContainer
	_board.picked.connect(_pick_mission)
	_board.moved.connect(func(i: int, pos: Vector2) -> void: pin(campaign().scenario_ids[i], pos))
	right.add_child(_board)
	_label(_mission_box, "Picked mission")
	var pin_hint := Label.new()
	pin_hint.text = "Drag its pin on the map to place it."
	pin_hint.theme_type_variation = &"DimLabel"
	_mission_box.add_child(pin_hint)
	_mission_form.changed.connect(_on_mission_field)
	_mission_box.add_child(_mission_form)
	_mission_box.add_child(_cue_count)
	_button(_mission_box, "Time Subtitles", time_subtitles)
	_button(_mission_box, "Open in Scenario Editor", _open_in_scenario_editor)
	right.add_child(_mission_box)
	_ask = CONFIRMATION.instantiate()
	_ask.visible = false
	_ask.window_title = "Delete Campaign"
	add_child(_ask)
	_ask.ok_pressed.connect(_confirm_delete)
	_ask.cancel_pressed.connect(_ask.hide)
	_ask.close_pressed.connect(_ask.hide)


## Ask for the name and teaser of a new campaign and open it.
func ask_new() -> void:
	var c := new_campaign()
	var dialog := FormDialog.new(
		self,
		"New Campaign",
		func(form: PropertyForm) -> bool:
			form.apply(c)
			shell.open_document(EditorDocument.new("campaigns", c))
			return true
	)
	dialog.form.build(c, ["title", "blurb"])
	var later := Label.new()
	later.text = "Then add missions, pictures and a description here."
	later.theme_type_variation = &"DimLabel"
	dialog.box.add_child(later)
	dialog.show()


func _picked() -> int:
	var items := _mission_list.get_selected_items()
	return items[0] if not items.is_empty() else -1


func _on_file(id: int) -> void:
	match id:
		0:
			shell.guard(ask_new)
		1:
			shell.save()
		2:
			shell.save_as()
		3:
			shell.request_exit()


static func _label(box: Container, text: String) -> void:
	EditorShell.section(box, text)


static func _button(box: Container, text: String, pressed: Callable) -> void:
	var b := Button.new()
	b.text = text
	EditorIcons.decorate(b)
	b.pressed.connect(pressed)
	box.add_child(b)
