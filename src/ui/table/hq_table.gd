class_name HQTable
extends Node3D
## The command post: the table with its map and props, the tent and the world outside it.
## Plays one [Mission]: moves it on every frame, keeps the sky at its time of day and tells its
## triggers what the player drew and made. The mission starts paused; the clock starts it.

## The mission is set up and on the table.
signal loaded

## Seconds after loading before props make impact sounds (they settle onto the table first).
const QUIET_START_S := 1.0
## Height above the map where counters are dropped, in metres.
const COUNTER_DROP_M := 0.05

## The scenario played when the table is run on its own (no scenario chosen in the menus).
@export var scenario_id := "us_crested_cap"

## The mission being played; null while loading or if the scenario could not be loaded.
var mission: Mission
## The scenario being played; null before [method play].
var current_scenario: ScenarioData

var _spotted: Dictionary[SimUnit, bool] = {}
var _hints: Array[ScriptDialog] = []  # every dialog shown, for the recall_hint key
var _recalled := -1  # the hint shown again now; -1 when none is

@onready var map: TableMap = %MapController
@onready var camera: TableCamera = %CameraController
@onready var sky: SkyController = %EnvironmentController
@onready var clock: TableClock = %Clock
@onready var drawing: MapDrawing = %Drawing
@onready var counters: CounterDrawer = %Counters
@onready var documents: TableDocuments = %Documents
@onready var radio: TableRadio = %RadioController
@onready var subtitles: RadioSubtitles = %RadioSubtitles
@onready var dialog: MissionDialog = %MissionDialog
@onready var loading: LoadingScreen = %LoadingScreen
@onready var pause: PauseMenu = %PauseMenu
@onready var combat_sounds: CombatSounds = %CombatSounds
@onready var sim_overlay: SimOverlay = %SimOverlay
@onready var protractor_print: ProtractorPrint = %ProtractorPrint


func _ready() -> void:
	if Session.scenario:
		play(Session.scenario, Session.assignments, Session.states)
		return
	var scenario := Content.scenario(scenario_id)
	if scenario == null:
		Log.error("table", "no scenario '%s'" % scenario_id)
		return
	play(scenario, MissionSetup.default_assignments(scenario))


## Set the table up for [param scenario] with [param assignments] (slot key -> unit id) starting
## from [param states] (by unit id), behind the loading screen; [signal loaded] when the mission
## is on the table.
func play(
	scenario: ScenarioData,
	assignments: Dictionary[String, String],
	states: Dictionary[String, UnitState] = {}
) -> void:
	loading.open(scenario, "Initializing mission")
	await _next_step()
	current_scenario = scenario
	var m := MissionSetup.build(scenario, assignments, 0, states)
	if m == null:
		loading.say("This mission could not be loaded.")
		return
	var world := m.world
	loading.say("Initializing terrain")
	await _next_step()
	map.show_terrain(world.terrain)
	protractor_print.print_for(map.print_scale)
	map.map.show_drawings(scenario.drawings)
	drawing.show_scenario(scenario.drawings)
	sky.set_weather(scenario.weather, scenario.start_time.get_slice("-", 1).to_int())
	world.navigation.changed.connect(map.refresh)
	loading.say("Planning routes")
	await _next_step()
	MissionSetup.warm_paths(world)
	loading.say("Initializing radio")
	await _next_step()
	documents.show_mission(m, scenario.briefing)
	m.radio.transmission_heard.connect(_on_transmission_heard)
	m.radio.message_sent.connect(_on_message_sent)
	radio.tune(m.radio)
	subtitles.listen(m.radio)
	radio.talking.connect(_on_talking)
	radio.partial_heard.connect(subtitles.show_partial)
	radio.heard.connect(subtitles.show_result)
	radio.replied.connect(subtitles.show_reply)
	subtitles.typed.connect(radio.send)
	m.triggers.dialog_opened.connect(_on_dialog_opened)
	m.triggers.dialog_closed.connect(
		func(_d: ScriptDialog) -> void:
			if m.triggers.current_dialog() == null:
				dialog.dismiss()
	)
	dialog.closed.connect(_on_dialog_closed)
	loading.say("Placing unit counters")
	await _next_step()
	world.events.contact_gained.connect(_on_contact_gained)
	world.events.unit_joined.connect(_on_unit_joined)
	combat_sounds.listen(world.events)
	var script_sounds := ScriptSoundPlayer.new()
	add_child(script_sounds)
	script_sounds.listen(m.triggers.sounds)
	world.events.minefield_changed.connect(_on_minefield_changed.unbind(1))
	drawing.strokes_changed.connect(_on_strokes_changed)
	counters.counter_made.connect(_on_counter_made)
	for u in world.units:
		if u.playable:
			_place_counter(MilSymbol.Affiliation.FRIEND, u, u.position_m)
	mission = m
	sim_overlay.watch(m, map)
	m.ended.connect(_on_mission_ended.unbind(1))
	_on_minefield_changed()
	world.start()
	clock.world = world
	loading.hide()
	loaded.emit()
	await get_tree().create_timer(QUIET_START_S).timeout
	for node in %PhysicsObjects.get_children():
		if node is TableProp:
			(node as TableProp).sounds_enabled = true


## Let a frame draw, so the loading screen shows its new message.
func _next_step() -> void:
	await get_tree().process_frame


func _unhandled_input(event: InputEvent) -> void:
	# The table's root hears a key last: Esc that closed a prop or the map read view is used up.
	if event.is_action_pressed(&"pause_menu") and mission:
		get_viewport().set_input_as_handled()
		pause.open()
	elif event.is_action_pressed(&"recall_hint") and mission:
		get_viewport().set_input_as_handled()
		_recall_hint()


func _on_mission_ended() -> void:
	if Session.scenario == null:  # the table run on its own has no session to report to
		return
	Session.mission_over(mission)
	await get_tree().create_timer(2.0).timeout
	Session.goto(Session.Screen.DEBRIEF)


func _process(delta: float) -> void:
	if mission == null:
		return
	mission.triggers.camera_moved_m = camera.moved_m
	mission.triggers.camera_zooms = camera.zooms
	mission.update(delta)
	sky.time_of_day = mission.world.time_of_day_s()


func _place_counter(affiliation: MilSymbol.Affiliation, u: SimUnit, at_m: Vector2) -> void:
	counters.place(
		affiliation,
		u.template.kind,
		u.template.size,
		u.callsign,
		map.terrain_to_world(at_m) + Vector3.UP * COUNTER_DROP_M
	)


## A player unit saw an enemy for the first time this mission: a counter marks where.
func _on_unit_joined(u: SimUnit) -> void:
	if u.playable:
		_place_counter(MilSymbol.Affiliation.FRIEND, u, u.position_m)


func _on_contact_gained(observer: SimUnit, target: SimUnit) -> void:
	if observer.playable and not _spotted.has(target):
		_spotted[target] = true
		_place_counter(MilSymbol.Affiliation.ENEMY, target, target.position_m)


## Mark the minefields the player's side knows of: its own and the enemy's it has found.
func _on_minefield_changed() -> void:
	var known := mission.world.zones_of(SimZone.Kind.MINEFIELD).filter(
		func(z: SimZone) -> bool: return z.known_to(Stance.Side.FRIEND)
	)
	map.map.show_minefields(known, Stance.Side.FRIEND)
	map.refresh()


func _on_strokes_changed(count: int) -> void:
	mission.triggers.drawings = count


func _on_counter_made(count: int) -> void:
	mission.triggers.counters = count


func _on_transmission_heard(text: String, _orders: Array[RadioOrder]) -> void:
	documents.add_transcript("PLAYER", text)


func _on_message_sent(message: RadioMessage) -> void:
	documents.add_transcript(message.speaker() if message.speaker() else "HQ", message.text)


func _on_talking(on: bool) -> void:
	if on:
		subtitles.show_partial("")


func _on_dialog_opened(d: ScriptDialog) -> void:
	_hints.append(d)
	_recalled = -1
	documents.add_transcript(TableDocuments.HINT, d.text)
	_show_dialog(d)


## Show the last hint again, or one older each press while one is shown again; not over a
## dialog the mission is waiting on.
func _recall_hint() -> void:
	if _hints.is_empty() or (_recalled < 0 and mission.triggers.current_dialog() != null):
		return
	_recalled = _hints.size() - 1 if _recalled < 0 else maxi(_recalled - 1, 0)
	_show_dialog(_hints[_recalled])


func _show_dialog(d: ScriptDialog) -> void:
	var item: Node = null
	if d.target != "":
		item = get_node_or_null(d.target)
		if item == null:
			item = find_child(d.target.trim_prefix("%"), true, false)
		if item == null:
			Log.warn("table", "dialog points at unknown item '%s'" % d.target)
	var point := Callable()
	if item or d.position_m.is_finite():
		point = _screen_point.bind(item, d.position_m)
	dialog.open(d.text, point)


## Where a dialog's line ends on screen: at [param item] if set, else at map point
## [param at_m]; INF if neither is on screen.
func _screen_point(item: Node, at_m: Vector2) -> Vector2:
	if item is Control:
		return (item as Control).get_global_rect().get_center()
	var view := get_viewport().get_camera_3d()
	if item is Node3D:
		var p := (item as Node3D).global_position
		return view.unproject_position(p) if not view.is_position_behind(p) else Vector2.INF
	return map.terrain_to_screen(at_m)


## The dialog went away: the triggers go on, and the mission runs or stands as the clock says.
func _on_dialog_closed() -> void:
	if _recalled >= 0:  # a hint shown again: the mission is not waiting on it
		_recalled = -1
		return
	mission.triggers.close_dialog()
	clock.apply()
