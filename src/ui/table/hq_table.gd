class_name HQTable
extends Node3D
## The command post: the table with its map and props, the tent and the world outside it.
## Sets the table up for a scenario: its map, start time and weather.

## Seconds after loading before props make impact sounds (they settle onto the table first).
const QUIET_START_S := 1.0

## The scenario shown until the mission flow (phase 7) passes one in.
@export var scenario_id := "us_crested_cap"

@onready var map: TableMap = %MapController
@onready var sky: SkyController = %EnvironmentController


func _ready() -> void:
	var scenario := Content.scenario(scenario_id)
	if scenario == null:
		Log.error("table", "no scenario '%s'" % scenario_id)
		return
	var terrain := Content.terrain(scenario.terrain_id)
	if terrain:
		map.show_terrain(TerrainModel.new(terrain, Content.all_brushes()))
		map.map.show_drawings(scenario.drawings)
	sky.time_of_day = SimWorld.parse_time_of_day(scenario.start_time)
	sky.set_weather(scenario.weather, scenario.start_time.get_slice("-", 1).to_int())
	await get_tree().create_timer(QUIET_START_S).timeout
	for node in %PhysicsObjects.get_children():
		if node is TableProp:
			(node as TableProp).sounds_enabled = true
