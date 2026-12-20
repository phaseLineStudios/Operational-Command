class_name CounterDrawer
extends Node
## The counter drawer: click it to make a counter in the dialog; new counters land beside the
## drawer. The table also places counters on the map itself (the player's units at the start,
## enemies when first spotted).

## The player made a counter; [param count] counters made so far.
signal counter_made(count: int)

## A new counter within this of another (centre to centre, across the table) goes on top of it.
const STACK_REACH_M := 0.024
## How far above the counter under it a new counter starts.
const STACK_STEP_M := 0.02

## The drawer box (clickable).
@export var drawer: StaticBody3D
## The dialog that makes a counter.
@export var dialog: CounterDialog
## Where counters from the drawer land.
@export var spawn_point: Marker3D
## Parent of the counters.
@export var props: Node

## Counters the player made from the drawer.
var made := 0

var _scene := preload("res://ui/table/unit_counter.tscn")


func _ready() -> void:
	drawer.input_ray_pickable = true
	drawer.input_event.connect(_on_drawer_input)
	dialog.create_requested.connect(_on_create_requested)


## A new counter at [param at] on the table, above any counter already there (two counters made
## inside each other stay stuck together).
func place(
	affiliation: MilSymbol.Affiliation,
	kind: UnitData.Kind,
	size: UnitData.Size,
	callsign: String,
	at: Vector3
) -> UnitCounter:
	var counter: UnitCounter = _scene.instantiate()
	counter.setup(affiliation, kind, size, callsign)
	props.add_child(counter)
	for other in props.get_children():
		var c := other as UnitCounter
		if c and c != counter:
			var d := c.global_position - at
			if Vector2(d.x, d.z).length() < STACK_REACH_M:
				at.y = maxf(at.y, c.global_position.y + STACK_STEP_M)
	counter.global_position = at
	counter.sounds_enabled = true
	return counter


func _on_drawer_input(
	_camera: Node, event: InputEvent, _at: Vector3, _normal: Vector3, _shape: int
) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		dialog.popup_centered()
		dialog.grab_focus()


func _on_create_requested(
	affiliation: MilSymbol.Affiliation, kind: UnitData.Kind, size: UnitData.Size, callsign: String
) -> void:
	place(affiliation, kind, size, callsign, spawn_point.global_position + Vector3(0.2, 0, 0))
	made += 1
	counter_made.emit(made)
