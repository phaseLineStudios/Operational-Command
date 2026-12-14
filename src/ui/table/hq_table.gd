class_name HQTable
extends Node3D
## The command post: the table with its map and props, the tent and the world outside it.
## Plays one [Mission]: moves it on every frame, keeps the sky at its time of day and tells its
## triggers what the player drew and made. The mission starts paused; the clock starts it.

## Seconds after loading before props make impact sounds (they settle onto the table first).
const QUIET_START_S := 1.0
## Height above the map where counters are dropped, in metres.
const COUNTER_DROP_M := 0.05

## The scenario played until the mission flow (phase 7) passes one in.
@export var scenario_id := "us_crested_cap"

## The mission being played; null if the scenario could not be loaded.
var mission: Mission

var _spotted: Dictionary[SimUnit, bool] = {}

@onready var map: TableMap = %MapController
@onready var sky: SkyController = %EnvironmentController
@onready var clock: TableClock = %Clock
@onready var drawing: MapDrawing = %Drawing
@onready var counters: CounterDrawer = %Counters


func _ready() -> void:
	var scenario := Content.scenario(scenario_id)
	if scenario == null:
		Log.error("table", "no scenario '%s'" % scenario_id)
		return
	play(scenario, MissionSetup.default_assignments(scenario))


## Set the table up for [param scenario] with [param assignments] (slot key -> unit id).
func play(scenario: ScenarioData, assignments: Dictionary[String, String]) -> void:
	mission = MissionSetup.build(scenario, assignments)
	if mission == null:
		return
	var world := mission.world
	map.show_terrain(world.terrain)
	map.map.show_drawings(scenario.drawings)
	drawing.show_scenario(scenario.drawings)
	sky.set_weather(scenario.weather, scenario.start_time.get_slice("-", 1).to_int())
	world.navigation.changed.connect(map.refresh)
	world.events.contact_gained.connect(_on_contact_gained)
	drawing.strokes_changed.connect(_on_strokes_changed)
	counters.counter_made.connect(_on_counter_made)
	for u in world.units:
		if u.playable:
			_place_counter(MilSymbol.Affiliation.FRIEND, u, u.position_m)
	world.start()
	clock.world = world
	await get_tree().create_timer(QUIET_START_S).timeout
	for node in %PhysicsObjects.get_children():
		if node is TableProp:
			(node as TableProp).sounds_enabled = true


func _process(delta: float) -> void:
	if mission == null:
		return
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
func _on_contact_gained(observer: SimUnit, target: SimUnit) -> void:
	if observer.playable and not _spotted.has(target):
		_spotted[target] = true
		_place_counter(MilSymbol.Affiliation.ENEMY, target, target.position_m)


func _on_strokes_changed(count: int) -> void:
	mission.triggers.drawings = count


func _on_counter_made(count: int) -> void:
	mission.triggers.counters = count
