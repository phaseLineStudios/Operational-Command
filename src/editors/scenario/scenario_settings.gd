class_name ScenarioSettings
extends RefCounted
## The scenario's own settings ([method open]) and the New Scenario dialog ([method create]):
## title, description, pictures, terrain, difficulty, campaign-map pin, intro video, and the
## deployment (points, the units on offer, replacement, equipment and ammunition pools).

const ABOUT: Array[String] = ["title", "description", "preview_path", "difficulty", "video_path"]
const ADVANCED: Array[String] = ["order", "map_position"]
const TERRAIN_HELP := "The map the mission is played on. Make terrains in the terrain editor."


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
	dialog.form.add_field("Terrain", TERRAIN_HELP, terrain)
	var later := Label.new()
	later.text = "Briefing, weather, units on offer and the rest: Attributes menu, any time."
	later.theme_type_variation = &"DimLabel"
	later.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.box.add_child(later)
	# opening a scenario another way (File > Open) makes the question moot
	editor.shell.opened.connect(dialog.window.queue_free.unbind(1), CONNECT_ONE_SHOT)
	dialog.show()


## Edit the open scenario's settings in [param editor].
static func open(editor: ScenarioEditor) -> void:
	var data := editor.doc_data()
	var terrain := _terrain_choice(data.terrain_id)
	var recruits: Dictionary[String, CheckBox] = {}
	var ammo: Dictionary[Ammo.Type, SpinBox] = {}
	var forms: Array[PropertyForm] = []  # filled below; the callback reads them on OK
	var dialog := FormDialog.new(
		editor,
		"Scenario Settings",
		func(_form: PropertyForm) -> bool:
			var ids: Array[String] = []
			for id in recruits:
				if recruits[id].button_pressed:
					ids.append(id)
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
					forms[0].apply(data)
					forms[1].apply(data.deployment)
					forms[2].apply(data.deployment)
					forms[3].apply(data)
					data.deployment.recruit_ids = ids
					data.deployment.ammo_pools = pools
					data.terrain_id = terrain_id
			)
			editor.show_terrain()
			return true
	)
	dialog.form.build(data, ABOUT)
	dialog.form.add_field("Terrain", TERRAIN_HELP, terrain)
	var deployment := dialog.add_section("Unit selection", data.deployment, ["unit_points"])
	_recruits(deployment.get_parent() as Container, data.deployment.recruit_ids, recruits)
	var supplies := dialog.add_section(
		"Supplies before the mission",
		data.deployment,
		["replacement_pool", "equipment_pool"],
		false
	)
	for type: Ammo.Type in Ammo.Type.values():
		if type == Ammo.Type.NONE:
			continue
		var spin := SpinBox.new()
		spin.max_value = 100000
		spin.value = data.deployment.ammo_pools.get(type, 0)
		var name := ScenarioEdits.label(Ammo.Type.keys(), type + 1)
		supplies.add_field("%s rounds" % name, "Ammunition of this kind for resupply.", spin)
		ammo[type] = spin
	dialog.add_section(ScenarioDialogs.ADVANCED, data, ADVANCED, false)
	forms.append(dialog.form)
	forms.append_array(dialog.sections)
	dialog.show()


# The units the player may pick, as a box per unit under [param box]; [param boxes] gets them
# by unit id.
static func _recruits(box: Container, picked: Array[String], boxes: Dictionary) -> void:
	var title := Label.new()
	title.text = "Units the player may pick"
	title.tooltip_text = "Ticked units are offered at unit selection."
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(title)
	var filter := LineEdit.new()
	filter.placeholder_text = "Filter by name"
	filter.clear_button_enabled = true
	box.add_child(filter)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 200
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	box.add_child(scroll)
	var units := Content.all_units()
	units.sort_custom(func(a: UnitData, b: UnitData) -> bool: return a.title < b.title)
	for u in units:
		var check := CheckBox.new()
		check.text = u.title
		check.tooltip_text = "%s (%s, %d points)" % [u.id, u.role, u.cost]
		check.button_pressed = u.id in picked
		list.add_child(check)
		boxes[u.id] = check
	filter.text_changed.connect(
		func(text: String) -> void:
			for c: Node in list.get_children():
				var check := c as CheckBox
				check.visible = text == "" or check.text.containsn(text)
	)


static func _terrain_choice(current: String) -> OptionButton:
	var option := OptionButton.new()
	for id in Content.ids("terrains"):
		option.add_icon_item(EditorIcons.named("map"), id)
		if id == current:
			option.select(option.item_count - 1)
	return option
