class_name DebugMissionTab
extends VBoxContainer
## The debug menu's Mission tab: each objective of the mission on the table, with buttons to
## complete, fail or reset it.

const STATES: Array[MissionObjectives.State] = [
	MissionObjectives.State.SUCCESS, MissionObjectives.State.FAILED, MissionObjectives.State.PENDING
]
const BUTTONS: Array[String] = ["Complete", "Fail", "Reset"]

var _status := Label.new()
var _grid := GridContainer.new()


func _init() -> void:
	name = "Mission"
	var row := HBoxContainer.new()
	var refresh_button := Button.new()
	refresh_button.text = "Refresh"
	refresh_button.pressed.connect(refresh)
	row.add_child(refresh_button)
	row.add_child(_status)
	add_child(row)
	_grid.columns = 2
	add_child(_grid)


## Show the mission now on the table.
func refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var table := get_tree().current_scene as HQTable
	if table == null or table.mission == null:
		_status.text = "No mission running. Start one on the HQ table."
		return
	_status.text = "Mission: %s" % table.current_scenario.title
	var objectives := table.mission.objectives
	if objectives.ids().is_empty():
		_status.text += " (no objectives)"
	for id in objectives.ids():
		var label := Label.new()
		var state := objectives.state(id)
		label.text = (
			"%s [%s]" % [_title(table.current_scenario, id), MissionObjectives.State.keys()[state]]
		)
		_grid.add_child(label)
		var buttons := HBoxContainer.new()
		for i in STATES.size():
			var b := Button.new()
			b.text = BUTTONS[i]
			b.disabled = state == STATES[i]
			var to := STATES[i]
			b.pressed.connect(
				func() -> void:
					objectives.set_state(id, to)
					refresh()
			)
			buttons.add_child(b)
		_grid.add_child(buttons)


static func _title(scenario: ScenarioData, id: String) -> String:
	if scenario.briefing:
		for o in scenario.briefing.objectives:
			if o.id == id and o.title:
				return o.title
	return id
