class_name SlotItem
extends PanelContainer
## A deployment slot: its title and roles, the unit in it. Takes units dropped on it, can be
## dragged to another slot or back to the pool, and is clicked to inspect its unit.

## A unit was dropped here (from the pool when [param from_slot] is empty).
signal dropped(key: String, unit_id: String, from_slot: String)
## The filled slot was clicked.
signal inspected(unit_id: String)

@export var hover_style_empty: StyleBox
@export var filled_style: StyleBox
@export var hover_style_filled: StyleBox
## Style while something that may not go here hovers.
@export var deny_hover_style: StyleBox
@export var sounds := UiSounds.new()

## Slot key.
var key := ""
## Whether a unit may be dropped here: [code]func(key, unit_id) -> bool[/code].
var accepts: Callable
var _slot: UnitSlot
var _number := ""
var _unit: UnitData
var _hovered := false
var _deny := false
## The scene's own panel style, shown when no other applies.
var _base: StyleBox

@onready var _icon: TextureRect = $Row/Icon
@onready var _title: Label = $Row/Column/Title
@onready var _info: Label = $Row/Column/Slot


func _ready() -> void:
	_base = get_theme_stylebox("panel")
	for c: Control in [$Row, _icon, $Row/Column, _title, _info]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	_refresh()


## Show [param slot], number [param index] of [param count].
func configure(slot: UnitSlot, index: int, count: int) -> void:
	_slot = slot
	key = slot.key
	_number = "Slot %d/%d" % [index, count]
	if is_node_ready():
		_refresh()


## Show [param unit] in the slot; null empties it.
func set_unit(unit: UnitData) -> void:
	_unit = unit
	_refresh()


func _refresh() -> void:
	if _slot == null:
		return
	var empty := MilSymbol.new()
	empty.affiliation = MilSymbol.Affiliation.FRIEND
	_icon.texture = (
		MilSymbol.for_unit(_unit, Stance.Side.FRIEND).texture(96) if _unit else empty.texture(96)
	)
	if _unit:
		_title.text = "%s • %s" % [_unit.title, _slot.title]
		_info.text = "%s • %s" % [_number, _unit.role]
	else:
		_title.text = "[Empty] • %s" % _slot.title
		_info.text = "%s • %s" % [_number, ", ".join(_slot.allowed_roles)]
	_restyle()


func _hover(on: bool) -> void:
	_hovered = on
	if not on:
		_deny = false
	elif _unit:
		sounds.play_hover(false)
	_restyle()


func _restyle() -> void:
	var style: StyleBox = null
	if _deny:
		style = deny_hover_style
	elif _unit:
		style = hover_style_filled if _hovered else filled_style
	elif _hovered:
		style = hover_style_empty
	# keep the base style: without it the theme's wider margins resize the item under the mouse
	add_theme_stylebox_override("panel", style if style else _base)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _unit:
		sounds.play_click(false)
		inspected.emit(_unit.id)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var ok := data is Dictionary and accepts.is_valid()
	if ok:
		var d: Dictionary = data
		var allowed: bool = accepts.call(key, d.get("unit_id", ""))
		ok = allowed
	_deny = not ok
	_restyle()
	return ok


func _drop_data(_at: Vector2, data: Variant) -> void:
	var d: Dictionary = data
	dropped.emit(key, d["unit_id"], d["slot"])


func _get_drag_data(_at: Vector2) -> Variant:
	if _unit == null:
		return null
	var preview := Label.new()
	preview.text = _unit.title
	set_drag_preview(preview)
	return {"unit_id": _unit.id, "slot": key}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_deny = false
		_restyle()
