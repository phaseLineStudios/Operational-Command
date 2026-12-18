class_name UnitEditor
extends Control
## The unit editor: a unit template's identity, map symbol, stats, equipment and logistics, with
## undo and the usual file handling. Its own screen from the main menu, or opened over the
## scenario editor ([member embedded]), where Exit closes it.

## Closed (only when [member embedded]).
signal closed

## The form, as sections [title, props, open at first]; equipment and ammunition follow
## "Combat".
const SECTIONS: Array[Array] = [
	["Map symbol", ["kind", "size", "modifier_1", "modifier_2"], true],
	["Deployment", ["role", "allowed_slots", "cost"], true],
	[
		"Combat",
		[
			"strength",
			"mobility",
			"speed_kph",
			"defense",
			"spot_m",
			"range_m",
			"morale",
			"is_engineer",
			"is_medical"
		],
		true
	],
	["Logistics", ["supply_transfer_rate", "supply_transfer_radius_m", "throughput"], false],
	[
		"Advanced",
		[
			"base_experience",
			"understrength_threshold",
			"ammo_low_threshold",
			"ammo_critical_threshold",
			"doctrine",
			"equipment_tags"
		],
		false
	],
]
## What the New Unit dialog asks; the rest keeps its defaults till edited.
const ESSENTIALS: Array[String] = ["title", "kind", "size", "mobility"]

## Over another editor: Exit closes instead of leaving to the main menu.
var embedded := false
## The open document.
var doc: EditorDocument
var _forms: Array[PropertyForm] = []
var _equipment: ResourceListField
var _ammo: Dictionary[Ammo.Type, SpinBox] = {}
var _category: OptionButton
var _categories: Array[UnitCategory] = []
var _rebuilding := false

@onready var shell: EditorShell = $Shell
@onready var _fields: VBoxContainer = %Fields
@onready var _symbols: Array[TextureRect] = [%Friend, %Enemy, %Neutral]
@onready var _attack: Label = %Attack


func _ready() -> void:
	if not embedded:
		Audio.stop_music()
	var menu := (%File as MenuButton).get_popup()
	var items: Array[String] = ["New", "Open", "Save", "Save As", "Exit"]
	for i in items.size():
		menu.add_item(items[i], i)
	menu.id_pressed.connect(_on_file)
	_categories = Content.all_unit_categories()
	shell.opened.connect(_on_opened)
	shell.open_document(doc if doc else EditorDocument.new("units", new_unit()))


## Open [param unit] (null: a new one) before the editor enters the tree.
func start_with(unit: UnitData) -> void:
	var copy: UnitData = Content.fresh("units", unit.id) if unit else null
	doc = EditorDocument.new("units", copy if copy else new_unit(), copy != null)


## A new unit with the defaults.
static func new_unit() -> UnitData:
	var u := UnitData.new()
	u.title = "New Unit"
	return u


## The unit being edited.
func unit() -> UnitData:
	return doc.resource as UnitData


## Leave (after the unsaved check).
func request_exit() -> void:
	if embedded:
		shell.guard(
			func() -> void:
				closed.emit()
				queue_free()
		)
	else:
		shell.request_exit()


func _on_opened(p_doc: EditorDocument) -> void:
	doc = p_doc
	doc.changed.connect(_on_changed)
	_build()
	_on_changed()


func _on_file(id: int) -> void:
	match id:
		0:
			shell.guard(ask_new)
		1:
			shell.request_open()
		2:
			shell.save()
		3:
			shell.save_as()
		4:
			request_exit()


func _build() -> void:
	_rebuilding = true
	var was_open: Dictionary[String, bool] = {}  # folds stay as the author left them
	for c in _fields.get_children():
		if c is FoldSection:
			was_open[(c as FoldSection).title] = (c as FoldSection).is_open()
		c.queue_free()
	_forms.clear()
	var u := unit()
	var top := _form(_fields, u, ["title"])
	_category = _category_choice(u.category_id)
	_category.item_selected.connect(_on_category)
	top.add_field("Faction", "The army it belongs to; groups units in lists.", _category)
	for section: Array in SECTIONS:
		var heading: String = section[0]
		var open: bool = was_open.get(heading.to_upper(), section[2])
		var fold := FoldSection.add(_fields, heading, open)
		var listed: Array = section[1]
		var props: Array[String] = []
		props.assign(listed)
		_form(fold.body, u, props)
		if heading == "Combat":
			_build_supplies(u, was_open)
	_rebuilding = false


func _build_supplies(u: UnitData, was_open: Dictionary[String, bool]) -> void:
	var gear_open: bool = was_open.get("EQUIPMENT", true)
	var gear := FoldSection.add(_fields, "Equipment", gear_open)
	_equipment = ResourceListField.new()
	_equipment.setup(
		self,
		u.equipment,
		EquipmentItem.new,
		func(e: EquipmentItem) -> String:
			var ammo := (
				""
				if e.ammo == Ammo.Type.NONE
				else " (%s)" % ScenarioEdits.label(Ammo.Type.keys(), e.ammo + 1)
			)
			return "%dx %s%s" % [e.count, e.name, ammo],
		["name", "category", "count", "ammo"]
	)
	_equipment.changed.connect(_on_equipment)
	gear.body.add_child(_equipment)
	var carried_open: bool = was_open.get("AMMUNITION CARRIED", true)
	var carried := FoldSection.add(_fields, "Ammunition carried", carried_open)
	var grid := PropertyForm.new()
	_ammo.clear()
	for type: Ammo.Type in Ammo.Type.values():
		if type == Ammo.Type.NONE:
			continue
		var spin := SpinBox.new()
		spin.max_value = 100000
		spin.value = u.ammo_caps.get(type, 0)
		spin.value_changed.connect(_on_ammo.unbind(1))
		var name := ScenarioEdits.label(Ammo.Type.keys(), type + 1)
		grid.add_field("%s rounds" % name, "Rounds of this kind the unit carries.", spin)
		_ammo[type] = spin
	carried.body.add_child(grid)


func _category_choice(current: String) -> OptionButton:
	var option := OptionButton.new()
	for c in _categories:
		option.add_item(c.title)
		if c.id == current:
			option.select(option.item_count - 1)
	return option


## Ask for the essentials of a new unit (name, type, echelon, movement) and open it.
func ask_new() -> void:
	var u := new_unit()
	var category := _category_choice(u.category_id)
	var dialog := FormDialog.new(
		self,
		"New Unit",
		func(form: PropertyForm) -> bool:
			form.apply(u)
			if category.selected >= 0:
				u.category_id = _categories[category.selected].id
			shell.open_document(EditorDocument.new("units", u))
			return true
	)
	dialog.form.build(u, ESSENTIALS)
	dialog.form.add_field("Faction", "The army it belongs to; groups units in lists.", category)
	dialog.show()


func _form(box: Container, u: UnitData, props: Array[String]) -> PropertyForm:
	var form := PropertyForm.new()
	form.build(u, props)
	form.changed.connect(_on_field.bind(form))
	box.add_child(form)
	_forms.append(form)
	return form


## Record a change to the unit made by [param apply] as an undo step.
func _change(action_name: String, apply: Callable, merge := true) -> void:
	if _rebuilding:
		return
	var u := unit()
	var before := u.to_dict()
	apply.call(u)
	var after := u.to_dict()
	if before != after:
		doc.act(action_name, _restore.bind(after), _restore.bind(before), true, merge)


func _on_field(prop: String, form: PropertyForm) -> void:
	_change(
		"Edit %s" % FieldTexts.label(unit(), prop),
		func(u: UnitData) -> void: u.set(prop, form.value(prop))
	)


func _on_category(i: int) -> void:
	var id := _categories[i].id
	_change("Edit Category", func(u: UnitData) -> void: u.category_id = id, false)


func _on_equipment() -> void:
	var items := _equipment.items
	_change(
		"Edit Equipment",
		func(u: UnitData) -> void:
			u.equipment.clear()
			for e in items:
				u.equipment.append(e.duplicate() as EquipmentItem),
		false
	)


func _on_ammo() -> void:
	var caps: Dictionary[Ammo.Type, int] = {}
	for type in _ammo:
		if _ammo[type].value > 0:
			caps[type] = int(_ammo[type].value)
	_change("Edit Ammunition", func(u: UnitData) -> void: u.ammo_caps = caps)


func _restore(state: Dictionary) -> void:
	var fresh := UnitData.from_dict(DictReader.new(state.duplicate(true)))
	var u := unit()
	EditorDocument.copy_stored(fresh, u)
	_build()


func _on_changed() -> void:
	var u := unit()
	var sides: Array[MilSymbol.Affiliation] = [
		MilSymbol.Affiliation.FRIEND, MilSymbol.Affiliation.ENEMY, MilSymbol.Affiliation.NEUTRAL
	]
	for i in sides.size():
		var s := MilSymbol.for_unit(u, Stance.Side.FRIEND)
		s.affiliation = sides[i]
		_symbols[i].texture = s.texture(96)
	_attack.text = (
		"Attack (fresh, full strength): %.1f" % CombatSystem.fresh_attack(u, Content.ammo_damage())
	)
	var title := u.id if u.id else "new unit"
	(%DocTitle as Label).text = "%s%s" % [title, " *" if doc.dirty() else ""]
