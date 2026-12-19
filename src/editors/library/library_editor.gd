class_name LibraryEditor
extends Control
## The editor of the equipment library: vehicle types or weapon types, as its shell's kind says,
## with undo and the usual file handling. Its own screen from the main menu, or opened over
## another editor ([member embedded]), where Exit closes it.

## Closed (only when [member embedded]).
signal closed

## Per kind: the form, as sections [title, props, open at first].
const SECTIONS: Dictionary[String, Array] = {
	"vehicles":
	[
		["Crew", ["crew", "seats", "crew_weapons"], true],
		["Armour", ["front_ke_mm", "front_heat_mm", "side_ke_mm", "side_heat_mm"], true],
		["Movement", ["mobility", "road_speed_kph", "country_speed_kph"], true],
		["Spotting", ["spot_m", "night_sight", "height_m", "noise"], true],
		["Sources", ["notes"], false],
	],
	"weapons":
	[
		["Ammunition", ["ammo", "rounds_per_shot", "shots_per_minute"], true],
		["Armour piercing", ["penetrator", "penetration_mm", "penetration_loss_per_km"], true],
		["Against people", ["lethal_radius_m"], true],
		[
			"Range and aim",
			[
				"min_range_m",
				"effective_range_m",
				"max_range_m",
				"fire_control",
				"missile_speed_mps"
			],
			true
		],
		["Sources", ["notes"], false],
	],
}
## Ranges the weapon preview lists penetration at, metres.
const PREVIEW_RANGES: Array[float] = [500.0, 1000.0, 2000.0, 3000.0]

## Over another editor: Exit closes instead of leaving to the main menu.
var embedded := false
## The open document.
var doc: EditorDocument
var _forms: Array[PropertyForm] = []
var _weapons: ResourceListField
var _rebuilding := false

@onready var shell: EditorShell = $Shell
@onready var _fields: VBoxContainer = %Fields
@onready var _summary: Label = %Summary


func _ready() -> void:
	if not embedded:
		Audio.stop_music()
	EditorIcons.menu(%File as MenuButton, ["New", "Open", "Save", "Save As", "Exit"], _on_file)
	shell.opened.connect(_on_opened)
	shell.open_document(doc if doc else EditorDocument.new(shell.kind, fresh(shell.kind)))


## A new vehicle or weapon type ([param kind]) with the defaults.
static func fresh(kind: String) -> Resource:
	var r: Resource = VehicleData.new() if kind == "vehicles" else WeaponData.new()
	r.set("title", "New Vehicle" if kind == "vehicles" else "New Weapon")
	return r


## Open [param id] of [param kind] before the editor enters the tree.
func start_with(kind: String, id: String) -> void:
	var copy := Content.fresh(kind, id)
	doc = EditorDocument.new(kind, copy if copy else fresh(kind), copy != null)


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
			shell.guard(
				func() -> void:
					shell.open_document(EditorDocument.new(shell.kind, fresh(shell.kind)))
			)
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
	var r := doc.resource
	_form(_fields, r, ["title"])
	var sections: Array = SECTIONS[doc.kind]
	for section: Array in sections:
		var heading: String = section[0]
		var open_first: bool = section[2]
		var open: bool = was_open.get(heading.to_upper(), open_first)
		var fold := FoldSection.add(_fields, heading, open)
		var listed: Array = section[1]
		var props: Array[String] = []
		props.assign(listed)
		_form(fold.body, r, props)
		if heading == "Armour" and r is VehicleData:
			_build_weapons(r as VehicleData, was_open)
	_rebuilding = false


func _build_weapons(v: VehicleData, was_open: Dictionary[String, bool]) -> void:
	var open_first: bool = was_open.get("WEAPONS", true)
	var fold := FoldSection.add(_fields, "Weapons", open_first)
	_weapons = ResourceListField.new()
	_weapons.choices["weapon_id"] = Content.ids("weapons")
	_weapons.setup(self, v.weapons, WeaponMount.new, mount_title, ["weapon_id", "count", "rounds"])
	_weapons.changed.connect(_on_weapons)
	fold.body.add_child(_weapons)


## "2x M240 7.62 mm, 5950 rounds": a mount as lists show it.
static func mount_title(m: WeaponMount) -> String:
	var w := Content.weapon(m.weapon_id) if m.weapon_id in Content.ids("weapons") else null
	var name := w.title if w else (m.weapon_id if m.weapon_id != "" else "(no weapon)")
	return "%dx %s, %d rounds" % [m.count, name, m.rounds]


## What the side panel says about [param r].
static func summary(r: Resource) -> String:
	if r is WeaponData:
		var w := r as WeaponData
		var lines := PackedStringArray()
		lines.append("Fires %s, one shot every %.1f s." % [Ammo.type_name(w.ammo), w.cycle_s()])
		if w.penetrator != WeaponData.Penetrator.NONE:
			for range_m in PREVIEW_RANGES:
				if w.reaches(range_m):
					lines.append("Pierces %.0f mm at %.0f m" % [w.penetration_at(range_m), range_m])
		return "\n".join(lines)
	var v := r as VehicleData
	var out := PackedStringArray(
		[
			"%d crew, %d seats." % [v.crew, v.seats],
			"Front: %.0f mm KE, %.0f mm HEAT" % [v.front_ke_mm, v.front_heat_mm],
			"Side: %.0f mm KE, %.0f mm HEAT" % [v.side_ke_mm, v.side_heat_mm],
		]
	)
	for m in v.weapons:
		out.append(mount_title(m))
	for m in v.crew_weapons:
		out.append("Crew: " + mount_title(m))
	return "\n".join(out)


func _form(box: Container, r: Resource, props: Array[String]) -> PropertyForm:
	var form := PropertyForm.new()
	form.choices["weapon_id"] = Content.ids("weapons")
	form.lists["crew_weapons"] = [WeaponMount.new, mount_title, ["weapon_id", "count", "rounds"]]
	form.build(r, props)
	form.changed.connect(_on_field.bind(form))
	box.add_child(form)
	_forms.append(form)
	return form


## Record a change made by [param apply] as an undo step.
func _change(action_name: String, apply: Callable, merge := true) -> void:
	if _rebuilding:
		return
	var r := doc.resource
	var before: Dictionary = r.call("to_dict")
	apply.call(r)
	var after: Dictionary = r.call("to_dict")
	if before != after:
		doc.act(action_name, _restore.bind(after), _restore.bind(before), true, merge)


func _on_field(prop: String, form: PropertyForm) -> void:
	_change(
		"Edit %s" % FieldTexts.label(doc.resource, prop),
		func(r: Resource) -> void: r.set(prop, form.value(prop))
	)


func _on_weapons() -> void:
	var items := _weapons.items
	_change(
		"Edit Weapons",
		func(r: Resource) -> void:
			var v := r as VehicleData
			v.weapons.clear()
			for m in items:
				v.weapons.append(m.duplicate() as WeaponMount),
		false
	)


func _restore(state: Dictionary) -> void:
	var reader := DictReader.new(state.duplicate(true))
	var copy: Resource = (
		VehicleData.from_dict(reader) if doc.kind == "vehicles" else WeaponData.from_dict(reader)
	)
	EditorDocument.copy_stored(copy, doc.resource)
	_build()


func _on_changed() -> void:
	_summary.text = summary(doc.resource)
	var id: String = doc.resource.get("id")
	var title := id if id else "new %s" % shell.noun
	(%DocTitle as Label).text = "%s%s" % [title, " *" if doc.dirty() else ""]
