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
	VIDEO,
	BRIEFING,
	UNIT_SELECT,
	TABLE,
	DEBRIEF,
	TERRAIN_EDITOR,
	SCENARIO_EDITOR,
	UNIT_EDITOR,
	CAMPAIGN_EDITOR,
	VEHICLE_EDITOR,
	WEAPON_EDITOR,
}

const SCENES: Dictionary[Screen, String] = {
	Screen.MAIN_MENU: "res://ui/menus/main_menu.tscn",
	Screen.CAMPAIGN_SELECT: "res://ui/menus/campaign_select.tscn",
	Screen.MISSION_SELECT: "res://ui/menus/mission_select.tscn",
	Screen.QUICK_PLAY: "res://ui/menus/quick_play.tscn",
	Screen.SETTINGS: "res://ui/menus/settings_menu.tscn",
	Screen.VIDEO: "res://ui/menus/mission_video.tscn",
	Screen.BRIEFING: "res://ui/menus/briefing.tscn",
	Screen.UNIT_SELECT: "res://ui/menus/unit_select.tscn",
	Screen.TABLE: "res://ui/table/hq_table.tscn",
	Screen.DEBRIEF: "res://ui/menus/debrief.tscn",
	Screen.TERRAIN_EDITOR: "res://editors/terrain/terrain_editor.tscn",
	Screen.SCENARIO_EDITOR: "res://editors/scenario/scenario_editor.tscn",
	Screen.UNIT_EDITOR: "res://editors/unit/unit_editor.tscn",
	Screen.CAMPAIGN_EDITOR: "res://editors/campaign/campaign_editor.tscn",
	Screen.VEHICLE_EDITOR: "res://editors/library/vehicle_editor.tscn",
	Screen.WEAPON_EDITOR: "res://editors/library/weapon_editor.tscn",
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
## The scenario document the scenario editor opens next (back from a play-test, or sent from
## the campaign editor).
var scenario_document: EditorDocument

## The unit selection of [member _plan_key] (save and scenario), kept until a mission ends so
## leaving and coming back neither loses the picks nor refills the pools.
var _plan: DeploymentPlan
var _plan_key := ""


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


## Play [param s] in [param p_mode] (a quick-play scenario has no campaign or save): its intro
## video if it has one, then the briefing.
func choose_scenario(s: ScenarioData, p_mode: Mode) -> void:
	mode = p_mode
	scenario = s
	if mode != Mode.CAMPAIGN:
		campaign = null
		save = null
	goto(Screen.VIDEO if s.video_path != "" else Screen.BRIEFING)


## The unit selection for the current scenario: the one made earlier for this save and scenario
## if no mission has ended since, else a fresh one with the recruits in the states they start in.
func plan() -> DeploymentPlan:
	var key := "%s/%s" % [save.save_id if save else "", scenario.id]
	if _plan and _plan_key == key:
		return _plan
	var recruits: Array[UnitData] = []
	for id in scenario.deployment.recruit_ids:
		var t := Content.unit(id)
		if t:
			recruits.append(t)
	_plan = DeploymentPlan.new(scenario.deployment, recruits, _start_states(recruits))
	_plan_key = key
	return _plan


## Deploy [param p]'s units and go to the table. In a campaign, supply and replacements given
## before the mission's first play are kept in the save.
func deploy(p: DeploymentPlan) -> void:
	assignments = p.assignments.duplicate()
	states = {}
	for id in p.deployed_states():
		states[id] = p.states[id].duplicate(true)
	if save:
		if not save.is_mission_completed(scenario.id):
			var changed := p.changed_states()
			for id in changed:
				save.unit_states[id] = changed[id].duplicate(true)
		var templates: Array[UnitData] = []
		for id: String in assignments.values():
			templates.append(p.recruit(id))
		CampaignProgress.begin(save, scenario.id, templates)
		saves.write(save)
	goto(Screen.TABLE)


## Drop the kept unit selection; the next one starts fresh.
func forget_plan() -> void:
	_plan = null


## [param m] is over ([param aborted] when the player quit it): score it and, in a campaign,
## write it into the save.
func mission_over(m: Mission, aborted := false) -> MissionResult:
	result = MissionResult.compute(m, scenario, aborted)
	forget_plan()
	if save:
		CampaignProgress.finish(save, result, m.world.units)
		saves.write(save)
	return result


## Play-test the scenario in [param doc] (a copy of it, as it is now) from its briefing; leaving
## the mission returns to the scenario editor with [param doc] open.
func playtest(doc: EditorDocument) -> void:
	scenario_document = doc
	var source: ScenarioData = doc.resource
	var copy := ScenarioData.from_dict(DictReader.new(source.to_dict()))
	if copy.id == "":
		copy.id = "playtest"
	forget_plan()
	choose_scenario(copy, Mode.PLAYTEST)


## Leave the mission for the screen it was chosen from.
func leave_mission() -> void:
	match mode:
		Mode.CAMPAIGN:
			goto(Screen.MISSION_SELECT)
		Mode.PLAYTEST:
			goto(Screen.SCENARIO_EDITOR)
		_:
			goto(Screen.QUICK_PLAY)


func _start_states(templates: Array[UnitData]) -> Dictionary[String, UnitState]:
	if save:
		return CampaignProgress.states_for(save, scenario.id, templates)
	var out: Dictionary[String, UnitState] = {}
	for t in templates:
		out[t.id] = UnitState.fresh(t)
	return out
