class_name CounterDialog
extends Window
## Asks what a new counter shows: affiliation, unit kind, size and callsign.

## The player asked for a counter.
signal create_requested(
	affiliation: MilSymbol.Affiliation, kind: UnitData.Kind, size: UnitData.Size, callsign: String
)

@onready var _affiliation: OptionButton = %Affiliation
@onready var _kind: OptionButton = %Type
@onready var _size: OptionButton = %Size
@onready var _callsign: LineEdit = %Callsign


func _ready() -> void:
	close_requested.connect(hide)
	(%Close as Button).pressed.connect(hide)
	(%Create as Button).pressed.connect(_on_create)
	for key: String in MilSymbol.Affiliation.keys():
		_affiliation.add_item(key)
	for key: String in UnitData.Kind.keys():
		_kind.add_item(key)
	for key: String in UnitData.Size.keys():
		_size.add_item(key)
	_size.selected = UnitData.Size.PLATOON
	_callsign.text = "ALPHA"


func _on_create() -> void:
	var callsign := _callsign.text.strip_edges().to_upper()
	create_requested.emit(
		_affiliation.selected as MilSymbol.Affiliation,
		_kind.selected as UnitData.Kind,
		_size.selected as UnitData.Size,
		callsign if not callsign.is_empty() else "UNIT"
	)
	hide()
