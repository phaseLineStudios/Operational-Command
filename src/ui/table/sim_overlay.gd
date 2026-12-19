class_name SimOverlay
extends Control
## Developer view of the simulation over the table (both sides): unit symbols, planned paths
## and destinations, labels (callsign, last radio order, behaviour, combat mode), strength /
## morale / fuel bars, units in recent combat and lines between units that fired. Its switches
## are in the debug menu's Scene tab.

## Colours by side (friend, enemy).
const SIDE_COLORS: Array[Color] = [Color(0.09, 0.43, 0.78), Color(0.78, 0.16, 0.12)]
## Seconds a shot stays drawn and a unit counts as in combat.
const HOT_S := 5.0
## Symbol size in pixels.
const ICON_PX := 26
## Bar colours: strength, morale, fuel.
const BAR_COLORS: Array[Color] = [
	Color(0.12, 0.65, 0.28), Color(0.16, 0.42, 0.78), Color(0.75, 0.65, 0.15)
]

@export_group("Debug")
## Draw the overlay.
@export var debug_sim_overlay := false:
	set(v):
		debug_sim_overlay = v
		queue_redraw()
## Unit symbols.
@export var show_icons := true
## Planned movement paths.
@export var show_paths := true
## Rings at destinations.
@export var show_destinations := true
## Callsign, behaviour, combat mode and posture.
@export var show_labels := true
## The last order heard on the radio, in the label.
@export var show_orders := true
## Strength and morale bars (and fuel for vehicles).
@export var show_bars := true
## Labels in red while a unit is in combat.
@export var show_combat_hot := true
## Fuel bar for units that use fuel.
@export var show_fuel := true
## Lines from units that fired to their targets.
@export var show_combat_lines := true
## Shade the map by a movement profile's path costs (the map is drawn again).
@export_enum("Off", "Tracked", "Wheeled", "Foot", "Riverine") var debug_path_grid := 0:
	set(v):
		debug_path_grid = v
		_show_path_grid()

var _world: SimWorld
var _map: TableMap
var _orders: Dictionary[String, String] = {}
var _shots: Array[Dictionary] = []
var _icons: Dictionary[SimUnit, Texture2D] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Show [param mission] as drawn on [param map].
func watch(mission: Mission, map: TableMap) -> void:
	_world = mission.world
	_map = map
	_world.events.unit_fired.connect(_on_fired)
	mission.radio.transmission_heard.connect(_on_heard)


func _process(_delta: float) -> void:
	if debug_sim_overlay:
		queue_redraw()


func _on_fired(attacker: SimUnit, target: SimUnit, _ammo: Ammo.Type) -> void:
	if not debug_sim_overlay:
		return  # shots are only pruned while drawing
	_shots.append({"from": attacker, "to": target, "at": _world.time_s})


func _on_heard(_text: String, orders: Array[RadioOrder]) -> void:
	for o in orders:
		_orders[o.callsign] = RadioOrder.Kind.keys()[o.kind]


func _show_path_grid() -> void:
	if _map == null:
		return
	var grid: PathGrid = null
	if debug_path_grid > 0:
		grid = _world.navigation.grid(debug_path_grid - 1 as Mobility.Profile)
	_map.map.show_path_grid(grid)
	_map.refresh()


func _draw() -> void:
	if not debug_sim_overlay or _world == null:
		return
	var now := _world.time_s
	_shots = _shots.filter(func(s: Dictionary) -> bool: return now - (s["at"] as float) < HOT_S)
	if show_combat_lines:
		for s in _shots:
			var from := _screen((s["from"] as SimUnit).position_m)
			var to := _screen((s["to"] as SimUnit).position_m)
			if from.is_finite() and to.is_finite():
				draw_line(from, to, Color(1, 0.2, 0.1, 0.8), 2.0)
	for u in _world.units:
		if u.is_active():
			_draw_unit(u, now)


func _draw_unit(u: SimUnit, now: float) -> void:
	var at := _screen(u.position_m)
	if not at.is_finite():
		return
	var color := SIDE_COLORS[u.side]
	if show_paths and u.is_moving():
		var line := PackedVector2Array([at])
		for i in range(u.mover.index, u.mover.path.size()):
			var p := _screen(u.mover.path[i])
			if p.is_finite():
				line.append(p)
		if line.size() > 1:
			draw_polyline(line, color, 2.0)
	if show_destinations and u.mover.destination_m.is_finite():
		var dest := _screen(u.mover.destination_m)
		if dest.is_finite():
			draw_arc(dest, 6.0, 0, TAU, 16, color, 2.0)
	var half := Vector2.ONE * ICON_PX * 0.5
	if show_icons:
		if not _icons.has(u):
			_icons[u] = MilSymbol.for_unit(u.template, u.side).texture(ICON_PX)
		draw_texture_rect(_icons[u], Rect2(at - half, half * 2.0), false)
	var y := at.y + half.y + 2
	if show_bars:
		var values: Array[float] = [u.strength_ratio(), u.morale]
		if show_fuel and u.uses_fuel():
			values.append(u.fuel / SimUnit.FUEL_CAPACITY)
		for i in values.size():
			draw_rect(Rect2(at.x - half.x, y, ICON_PX, 3), Color(0, 0, 0, 0.35))
			draw_rect(Rect2(at.x - half.x, y, ICON_PX * clampf(values[i], 0, 1), 3), BAR_COLORS[i])
			y += 4
	if show_labels:
		var hot := show_combat_hot and now - u.last_hit_s < HOT_S
		var text_color := Color(1, 0.35, 0.3) if hot else Color.WHITE
		var font := get_theme_default_font()
		var line_y := y + 11
		var order: String = _orders.get(u.callsign, "") if show_orders else ""
		for text in label_lines(u, order):
			var pos := Vector2(at.x - half.x, line_y)
			draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color.BLACK)
			draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, text_color)
			line_y += 12


## The label lines for [param u] with its last radio order [param order] ("" for none).
static func label_lines(u: SimUnit, order: String) -> PackedStringArray:
	var lines := PackedStringArray([u.callsign + (" — " + order if order else "")])
	(
		lines
		. append(
			(
				"%s / %s"
				% [
					ScenarioEdits.label(Stance.Behaviour.keys(), u.behaviour),
					ScenarioEdits.label(Stance.CombatMode.keys(), u.combat_mode),
				]
			)
		)
	)
	var status := "str %d%% mor %d%%" % [roundi(u.strength_ratio() * 100), roundi(u.morale * 100)]
	if u.posture != SimUnit.Posture.NONE:
		status += " " + ScenarioEdits.label(SimUnit.Posture.keys(), u.posture).to_lower()
	if u.hazard != SimUnit.Hazard.NONE:
		status += " " + ScenarioEdits.label(SimUnit.Hazard.keys(), u.hazard).to_lower()
	lines.append(status)
	var up := UnitReports.vehicles_up(u)
	if up != "":
		lines.append(up)
	var on_foot := 0
	var riding := 0
	for t in u.teams:
		if t.vehicle:
			riding += t.men
		else:
			on_foot += t.men
	if on_foot + riding > 0:
		lines.append("%d riding, %d on foot" % [riding, on_foot])
	return lines


func _screen(pos_m: Vector2) -> Vector2:
	return _map.terrain_to_screen(pos_m)
