class_name ScenarioSettings
extends RefCounted
## The scenario's own settings ([method open]) and the New Scenario dialog ([method create]):
## title, description, pictures, terrain, difficulty, campaign-map pin, intro video, and the
## deployment (points, the units on offer, replacement, equipment and ammunition pools).

const PROPS: Array[String] = [
	"title", "description", "preview_path", "difficulty", "map_position", "order", "video_path"
]
const DEPLOYMENT_PROPS: Array[String] = ["unit_points", "replacement_pool", "equipment_pool"]


## Ask for a title and terrain and open a new scenario in [param editor].
static func create(editor: ScenarioEditor) -> void:
	var data := ScenarioData.new()
	data.title = "New Scenario"
	var terrain := _terrain_choice("")
	var dialog := FormDialog.new(
		editor,
		"New Scenario",
		func(form: PropertyForm) -> bool:
			if terrain.selected < 0:
				editor.shell.notify("Make a terrain first")
				return false
			form.apply(data)
			data.terrain_id = terrain.get_item_text(terrain.selected)
			editor.shell.open_document(EditorDocument.new("scenarios", data))
			return true
	)
	dialog.form.build(data, ["title"])
	_row(dialog.box, "Terrain", terrain)
	# opening a scenario another way (File > Open) makes the question moot
	editor.shell.opened.connect(dialog.window.queue_free.unbind(1), CONNECT_ONE_SHOT)
	dialog.show()


## Edit the open scenario's settings in [param editor].
static func open(editor: ScenarioEditor) -> void:
	var data := editor.doc_data()
	var deployment_form := PropertyForm.new()
	var terrain := _terrain_choice(data.terrain_id)
	var recruits := ItemList.new()
	var ammo: Dictionary[Ammo.Type, SpinBox] = {}
	var dialog := FormDialog.new(
		editor,
		"Scenario Settings",
		func(form: PropertyForm) -> bool:
			var ids: Array[String] = []
			for i in recruits.get_selected_items():
				ids.append(recruits.get_item_metadata(i))
			var pools: Dictionary[Ammo.Type, int] = {}
			for type in ammo:
				if ammo[type].value > 0:
					pools[type] = int(ammo[type].value)
			var terrain_id := (
				terrain.get_item_text(terrain.selected)
				if terrain.selected >= 0
				else data.terrain_id
			)
			editor.edit(
				"Scenario settings",
				func() -> void:
					form.apply(data)
					deployment_form.apply(data.deployment)
					data.deployment.recruit_ids = ids
					data.deployment.ammo_pools = pools
					data.terrain_id = terrain_id
			)
			editor.show_terrain()
			return true
	)
	dialog.form.build(data, PROPS)
	_row(dialog.box, "Terrain", terrain)
	dialog.box.add_child(HSeparator.new())
	deployment_form.build(data.deployment, DEPLOYMENT_PROPS)
	dialog.box.add_child(deployment_form)
	var label := Label.new()
	label.text = "Units on offer (Ctrl/Shift-click to pick several)"
	dialog.box.add_child(label)
	recruits.select_mode = ItemList.SELECT_MULTI
	recruits.custom_minimum_size.y = 180
	for u in Content.all_units():
		var i := recruits.add_item("%s (%s)" % [u.title, u.id])
		recruits.set_item_metadata(i, u.id)
		if u.id in data.deployment.recruit_ids:
			recruits.select(i, false)
	dialog.box.add_child(recruits)
	var grid := GridContainer.new()
	grid.columns = 4
	for type: Ammo.Type in Ammo.Type.values():
		if type == Ammo.Type.NONE:
			continue
		var spin := SpinBox.new()
		spin.max_value = 100000
		spin.value = data.deployment.ammo_pools.get(type, 0)
		var name := Label.new()
		name.text = ScenarioEdits.label(Ammo.Type.keys(), type + 1)
		grid.add_child(name)
		grid.add_child(spin)
		ammo[type] = spin
	var ammo_label := Label.new()
	ammo_label.text = "Ammunition pools"
	dialog.box.add_child(ammo_label)
	dialog.box.add_child(grid)
	dialog.show()


static func _terrain_choice(current: String) -> OptionButton:
	var option := OptionButton.new()
	for id in Content.ids("terrains"):
		option.add_item(id)
		if id == current:
			option.select(option.item_count - 1)
	return option


static func _row(box: Container, text: String, field: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"DimLabel"
	label.custom_minimum_size.x = PropertyForm.LABEL_WIDTH
	row.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	box.add_child(row)
