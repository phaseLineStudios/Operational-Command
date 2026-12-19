class_name DebugSaveEditor
extends VBoxContainer
## The debug menu's Save Editor tab: the loaded campaign save (name, current and furthest
## mission, completed missions, unit states). Every change is written to the save file at once.

const STATE_PROPS: Array[String] = ["strength", "injured", "spare", "cohesion", "experience"]

var _title := Label.new()
var _grid := GridContainer.new()


func _init() -> void:
	name = "Save Editor"
	var row := HBoxContainer.new()
	var refresh_button := Button.new()
	refresh_button.text = "Refresh"
	refresh_button.pressed.connect(refresh)
	row.add_child(refresh_button)
	row.add_child(_title)
	add_child(row)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)
	add_child(scroll)


## Show the save loaded now.
func refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var save := Session.save
	if save == null:
		_title.text = "No save loaded"
		return
	_title.text = save.save_name
	var name_edit := LineEdit.new()
	name_edit.text = save.save_name
	name_edit.text_submitted.connect(
		func(text: String) -> void: _change(func() -> void: save.save_name = text)
	)
	_row("Save Name", name_edit)
	_row("Campaign", _label(save.campaign_id))
	var missions := _mission_ids()
	_row("Current Mission", _mission_choice(missions, save.current_mission, "current_mission"))
	_row("Furthest Mission", _mission_choice(missions, save.furthest_mission, "furthest_mission"))
	var hours := int(save.total_playtime_seconds / 3600.0)
	var minutes := int(fmod(save.total_playtime_seconds / 60.0, 60.0))
	_row("Playtime", _label("%dh %dm" % [hours, minutes]))
	_heading("Completed Missions (%d)" % save.completed_missions.size())
	for id in save.completed_missions:
		_row(id, _button("Remove", func() -> void: save.completed_missions.erase(id)))
	var open := missions.filter(func(id: String) -> bool: return not id in save.completed_missions)
	_row("Add", _add_row(open, func(id: String) -> void: save.completed_missions.append(id)))
	_heading("Unit States (%d)" % save.unit_states.size())
	for id in save.unit_states:
		_unit_state(save, id)
	var units := Array(Content.ids("units")).filter(
		func(id: String) -> bool: return not save.unit_states.has(id)
	)
	var add_state := func(id: String) -> void:
		var template := Content.unit(id)
		if template:
			save.unit_states[id] = UnitState.fresh(template)
	_row("Add", _add_row(units, add_state))
	_row("", _button("Clear All States", func() -> void: save.unit_states.clear()))


func _unit_state(save: CampaignSave, id: String) -> void:
	var state := save.unit_states[id]
	var form := PropertyForm.new()
	form.build(state, STATE_PROPS)
	form.changed.connect(
		func(prop: String) -> void:
			state.set(prop, form.value(prop))
			Session.saves.write(save)
	)
	var box := VBoxContainer.new()
	form.visible = false
	var buttons := HBoxContainer.new()
	var edit := Button.new()
	edit.text = "Edit"
	edit.toggle_mode = true
	edit.toggled.connect(func(on: bool) -> void: form.visible = on)
	buttons.add_child(edit)
	buttons.add_child(_button("Remove", func() -> void: save.unit_states.erase(id)))
	box.add_child(buttons)
	box.add_child(form)
	_row(
		(
			"%s (str %.0f, %d damaged, %d lost, exp %.1f)"
			% [id, state.strength, state.damaged(), state.destroyed(), state.experience]
		),
		box
	)


func _mission_ids() -> Array[String]:
	var out: Array[String] = []
	if Session.campaign:
		out.assign(Session.campaign.scenario_ids)
	return out


func _mission_choice(missions: Array[String], current: String, prop: String) -> OptionButton:
	var option := OptionButton.new()
	option.add_item("(none)")
	for id in missions:
		option.add_item(id)
		if id == current:
			option.select(option.item_count - 1)
	var save := Session.save
	option.item_selected.connect(
		func(i: int) -> void:
			_change(func() -> void: save.set(prop, "" if i == 0 else option.get_item_text(i)))
	)
	return option


func _add_row(choices: Array, add: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c: String in choices:
		option.add_item(c)
	row.add_child(option)
	var add_picked := func() -> void:
		if option.selected >= 0:
			add.call(option.get_item_text(option.selected))
	row.add_child(_button("Add", add_picked))
	return row


## Make [param mutate]'s change, write the save and show it again.
func _change(mutate: Callable) -> void:
	mutate.call()
	Session.saves.write(Session.save)
	refresh()


func _button(text: String, mutate: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(_change.bind(mutate))
	return b


func _row(text: String, control: Control) -> void:
	var label := _label(text)
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_grid.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(control)


func _heading(text: String) -> void:
	var label := _label(text)
	label.add_theme_color_override("font_color", Color.YELLOW)
	_grid.add_child(label)
	_grid.add_child(Control.new())


static func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label
