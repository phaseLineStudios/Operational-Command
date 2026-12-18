class_name ScenarioSettings
extends RefCounted
## The scenario's own settings ([method open]) and the New Scenario dialog ([method create]):
## title, description, pictures, terrain, difficulty, campaign-map pin, intro video, and the
## deployment (points, the units on offer, replacement, equipment and ammunition pools).

const ABOUT: Array[String] = ["title", "description", "preview_path", "difficulty", "video_path"]
const ADVANCED: Array[String] = ["order", "map_position"]
const TERRAIN_HELP := "The map the mission is played on. Make terrains in the terrain editor."
## Supply sliders of the soldier and repair pools: icon, slider end, step.
const POOL_LOOK: Dictionary[String, Array] = {
	"replacement_pool": ["user-plus", 300, 5], "equipment_pool": ["tool", 500, 10]
}
## Supply sliders per ammunition: icon, slider end, step.
const AMMO_LOOK: Dictionary[String, Array] = {
	"SMALL_ARMS": ["crosshair", 20000, 100],
	"HEAVY_WEAPONS": ["stack-2", 5000, 50],
	"AUTOCANNON": ["bolt", 2000, 10],
	"TANK_GUN": ["target", 500, 5],
	"AT_ROCKET": ["rocket", 200, 1],
	"ATGM": ["target-arrow", 100, 1],
	"MORTAR_AP": ["bomb", 500, 5],
	"MORTAR_SMOKE": ["cloud", 200, 5],
	"MORTAR_ILLUM": ["sun-high", 200, 5],
	"ARTILLERY_AP": ["bomb", 500, 5],
	"ARTILLERY_SMOKE": ["cloud", 200, 5],
	"ARTILLERY_ILLUM": ["sun-high", 200, 5],
	"ENGINEER_MINE": ["flame", 200, 5],
	"ENGINEER_DEMO": ["flare", 200, 5],
	"ENGINEER_BRIDGE": ["building-bridge", 10, 1],
}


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
	var offer := UnitOffer.new()
	var supplies: Dictionary[String, Range] = {}  # a pool's field or an ammunition name
	var forms: Array[PropertyForm] = []  # filled below; the callback reads them on OK
	var dialog := FormDialog.new(
		editor,
		"Scenario Settings",
		func(_form: PropertyForm) -> bool:
			var pools: Dictionary[Ammo.Type, int] = {}
			for type: Ammo.Type in Ammo.Type.values():
				var name := Ammo.type_name(type)
				if supplies.has(name) and supplies[name].value > 0:
					pools[type] = int(supplies[name].value)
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
					forms[2].apply(data)
					data.deployment.recruit_ids = offer.offered()
					data.deployment.replacement_pool = int(supplies["replacement_pool"].value)
					data.deployment.equipment_pool = int(supplies["equipment_pool"].value)
					data.deployment.ammo_pools = pools
					data.terrain_id = terrain_id
			)
			editor.show_terrain()
			return true
	)
	dialog.form.build(data, ABOUT)
	dialog.form.add_field("Terrain", TERRAIN_HELP, terrain)
	var deployment := dialog.add_section("Unit selection", data.deployment, ["unit_points"])
	offer.setup(data.deployment.recruit_ids)
	deployment.get_parent().add_child(offer)
	var stock := FoldSection.add(dialog.box, "Supplies before the mission", false).body
	var d := data.deployment
	for prop: String in POOL_LOOK:
		var value: float = d.get(prop)
		supplies[prop] = _supply(
			stock, POOL_LOOK[prop], FieldTexts.label(d, prop), FieldTexts.help(d, prop), value
		)
	for type: Ammo.Type in Ammo.Type.values():
		if type == Ammo.Type.NONE:
			continue
		var name := Ammo.type_name(type)
		var have: float = d.ammo_pools.get(type, 0)
		var look: Array = AMMO_LOOK.get(name, ["package", 500, 10])
		supplies[name] = _supply(
			stock,
			look,
			"%s rounds" % name.capitalize(),
			"Ammunition of this kind for resupply before the mission.",
			have
		)
	dialog.add_section(ScenarioDialogs.ADVANCED, data, ADVANCED, false)
	forms.append(dialog.form)
	forms.append_array(dialog.sections)
	dialog.show()


# A supply row in [param box]: icon, name, slider and number; [param look] is the icon, the
# slider's end (typing more is fine) and its step. Returns the value's range.
static func _supply(
	box: Container, look: Array, title: String, help: String, value: float
) -> Range:
	var icon: String = look[0]
	var most: float = look[1]
	var step: float = look[2]
	var row := HBoxContainer.new()
	row.tooltip_text = help
	var picture := TextureRect.new()
	picture.texture = EditorIcons.named(icon)
	picture.custom_minimum_size = Vector2(16, 16)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"DimLabel"
	label.custom_minimum_size.x = PropertyForm.LABEL_WIDTH
	label.tooltip_text = help
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = help
	row.add_child(slider)
	var spin := SpinBox.new()
	spin.custom_minimum_size.x = 120
	slider.share(spin)  # one value, two faces; the slider's limits win, so set them after
	spin.max_value = most
	spin.step = step
	spin.allow_greater = true
	spin.value = value
	row.add_child(spin)
	box.add_child(row)
	return spin


static func _terrain_choice(current: String) -> OptionButton:
	var option := OptionButton.new()
	for id in Content.ids("terrains"):
		option.add_icon_item(EditorIcons.named("map"), id)
		if id == current:
			option.select(option.item_count - 1)
	return option
