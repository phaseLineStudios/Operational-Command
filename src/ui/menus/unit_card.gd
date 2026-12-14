class_name UnitCard
extends PanelContainer
## A recruit in the unit selection pool: symbol, name, role and strength, cost. Click to inspect,
## drag onto a slot to assign.

## The card was clicked.
signal selected(id: String)

@export var hover_style: StyleBox
@export var selected_style: StyleBox
@export var sounds := UiSounds.new()

## Template id of the unit shown.
var unit_id := ""
var _hovered := false
var _selected := false
## The scene's own panel style, shown when no other applies.
var _base: StyleBox

@onready var _icon: TextureRect = $Row/Icon
@onready var _name: Label = $Row/Text/Name
@onready var _role: Label = $Row/Text/Role
@onready var _cost: Label = $Row/Cost


func _ready() -> void:
	_base = get_theme_stylebox("panel")
	for c: Control in [$Row, _icon, _name, _role, _cost]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))


## Show [param unit] at [param state].
func show_unit(unit: UnitData, state: UnitState) -> void:
	unit_id = unit.id
	_icon.texture = MilSymbol.for_unit(unit, Stance.Side.FRIEND).texture(96)
	_name.text = unit.title
	_role.text = "%s • %d/%d" % [unit.role, roundi(state.strength), unit.strength]
	if state.strength <= 0.0:
		_role.text = "%s • DESTROYED" % unit.role
	_cost.text = "Cost: %d" % unit.cost
	tooltip_text = "%s (%s) • Cost: %d" % [unit.title, unit.role, unit.cost]


## Mark the card as the one inspected.
func set_selected(on: bool) -> void:
	_selected = on
	_restyle()


func _hover(on: bool) -> void:
	_hovered = on
	if on:
		sounds.play_hover(false)
	_restyle()


func _restyle() -> void:
	var style := selected_style if _selected else hover_style if _hovered else null
	# keep the base style: without it the theme's wider margins resize the item under the mouse
	add_theme_stylebox_override("panel", style if style else _base)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		sounds.play_click(false)
		selected.emit(unit_id)


func _get_drag_data(_at: Vector2) -> Variant:
	var preview := duplicate(0) as Control
	preview.size = size
	preview.modulate.a = 0.8
	set_drag_preview(preview)
	return {"unit_id": unit_id, "slot": ""}
