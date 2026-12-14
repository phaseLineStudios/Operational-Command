class_name SessionService
extends Node
## The game flow: what the player is playing (a campaign save, a quick-play scenario or an
## editor play-test), the mission's deployment and result, and moving between screens.

## How the current scenario is being played.
enum Mode { CAMPAIGN, QUICK_PLAY, PLAYTEST }
## The screens.
enum Screen {
	MAIN_MENU,
	CAMPAIGN_SELECT,
	MISSION_SELECT,
	QUICK_PLAY,
	SETTINGS,
	TABLE,
}

const SCENES: Dictionary[Screen, String] = {
	Screen.MAIN_MENU: "res://ui/menus/main_menu.tscn",
	Screen.CAMPAIGN_SELECT: "res://ui/menus/campaign_select.tscn",
	Screen.MISSION_SELECT: "res://ui/menus/mission_select.tscn",
	Screen.QUICK_PLAY: "res://ui/menus/quick_play.tscn",
	Screen.SETTINGS: "res://ui/menus/settings_menu.tscn",
	Screen.TABLE: "res://ui/table/hq_table.tscn",
}

var saves := SaveStore.new()
var mode := Mode.CAMPAIGN
var campaign: CampaignData
## The campaign save being played; null outside a campaign.
var save: CampaignSave
var scenario: ScenarioData
## Slot key -> unit template id of the deployed units.
var assignments: Dictionary[String, String] = {}
## Template id -> state the deployed units start with.
var states: Dictionary[String, UnitState] = {}
## How the last mission went; null before one ended.
var result: MissionResult


func _ready() -> void:
	SettingsFile.apply_bindings(SettingsFile.open())


## Change to [param screen].
func goto(screen: Screen) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(SCENES[screen])


## Play [param s] of [param c], from its mission select.
func open_campaign(c: CampaignData, s: CampaignSave) -> void:
	mode = Mode.CAMPAIGN
	campaign = c
	save = s
	goto(Screen.MISSION_SELECT)


## Play [param s] in [param p_mode] (a quick-play scenario has no campaign or save).
func choose_scenario(s: ScenarioData, p_mode: Mode) -> void:
	mode = p_mode
	scenario = s
	if mode != Mode.CAMPAIGN:
		campaign = null
		save = null
	# shortcut: deploys the default units at once; briefing and unit selection come in 7c.
	var templates: Array[UnitData] = []
	var picks := MissionSetup.default_assignments(s)
	for id: String in picks.values():
		templates.append(Content.unit(id))
	deploy(picks, _start_states(templates))


## Deploy [param p_assignments] with [param p_states] and go to the table.
func deploy(
	p_assignments: Dictionary[String, String], p_states: Dictionary[String, UnitState]
) -> void:
	assignments = p_assignments
	states = p_states
	if save:
		var templates: Array[UnitData] = []
		for id: String in assignments.values():
			templates.append(Content.unit(id))
		CampaignProgress.begin(save, scenario.id, templates)
		saves.write(save)
	goto(Screen.TABLE)


## [param m] is over ([param aborted] when the player quit it): score it and, in a campaign,
## write it into the save.
func mission_over(m: Mission, aborted := false) -> MissionResult:
	result = MissionResult.compute(m, scenario, aborted)
	if save:
		CampaignProgress.finish(save, result, m.world.units)
		saves.write(save)
	return result


## Leave the mission for the screen it was chosen from.
func leave_mission() -> void:
	goto(Screen.MISSION_SELECT if mode == Mode.CAMPAIGN else Screen.QUICK_PLAY)


func _start_states(templates: Array[UnitData]) -> Dictionary[String, UnitState]:
	if save:
		return CampaignProgress.states_for(save, scenario.id, templates)
	var out: Dictionary[String, UnitState] = {}
	for t in templates:
		out[t.id] = UnitState.fresh(t)
	return out
