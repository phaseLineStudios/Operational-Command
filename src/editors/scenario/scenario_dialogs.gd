class_name ScenarioDialogs
extends RefCounted
## The scenario editor's dialogs: configure what is on the map, and the scenario's settings,
## weather, briefing (objectives, intel board), custom radio commands and commanders. Each
## confirmed dialog is one undo step; trigger scripts are checked when a dialog that holds them
## is confirmed.

## What each kind on the map lets the author set (tasks add their own settings), as sections
## [title, props]: the first is the dialog's own form, an "Advanced" one starts folded.
const PICK_PROPS: Dictionary[ScenarioPick.Kind, Array] = {
	ScenarioPick.Kind.UNIT:
	[
		["", ["callsign", "side", "playable", "control", "stay_put", "miles", "voice"]],
		["Under fire", ["combat_mode", "behaviour"]],
		[ADVANCED, ["position_m"]],
	],
	ScenarioPick.Kind.SLOT:
	[
		["", ["title", "callsign", "allowed_roles", "miles", "voice"]],
		[ADVANCED, ["key", "start_position_m"]],
	],
	ScenarioPick.Kind.TASK: [["", []], [ADVANCED, ["position_m"]]],
	ScenarioPick.Kind.TRIGGER:
	[
		["", ["id", "title", "presence", "require_duration_s", "run_once"]],
		["Area", ["shape", "size_m"]],
		["Scripts", ["condition_expr", "on_activate_expr", "on_deactivate_expr"]],
		[ADVANCED, ["center_m"]],
	],
	ScenarioPick.Kind.AREA: [["", ["name", "kind", "radius_m"]], [ADVANCED, ["center_m"]]],
	ScenarioPick.Kind.MINEFIELD: [["", ["side", "radius_m"]], [ADVANCED, ["position_m"]]],
}
## Title of the sections that start folded: rarely needed, or easier done on the map.
const ADVANCED := "Advanced"
const SCRIPTS: Array[String] = ["condition_expr", "on_activate_expr", "on_deactivate_expr"]
## Task settings that are not the author's to set.
const TASK_INTERNAL: Array[String] = ["id", "unit_index", "prev_index", "next_index", "position_m"]

var editor: ScenarioEditor


func _init(p_editor: ScenarioEditor) -> void:
	editor = p_editor


## Problems in [param data]'s scripts, as a mission would find them.
static func script_problems(data: ScenarioData) -> PackedStringArray:
	return TriggerSystem.compile(data, MissionHost.new(data))["problems"]


## Sets up the script boxes of [param data]: suggestions, help and live checks. A trigger's
## boxes are checked with the mission script as it is now; the mission script on its own.
static func script_setup(data: ScenarioData) -> Callable:
	var host := MissionHost.new(data)
	return func(field: ScriptField, prop: String, text: String) -> void:
		var is_mission := prop == "mission_script"
		if is_mission:
			field.edit.custom_minimum_size.y = 420
		field.setup(
			text,
			host,
			func(source: String) -> ScriptCode:
				if is_mission:
					return ScriptCompiler.compile(source, host, null, true)
				var library := ScriptCompiler.compile(data.mission_script, host, null, true)
				return ScriptCompiler.compile(source, host, library)
		)


## Edit the mission script: shared functions and variables, setup and event handlers.
func mission_script() -> void:
	var data := editor.doc_data()
	var dialog := FormDialog.new(
		editor,
		"Mission Script",
		func(form: PropertyForm) -> bool:
			editor.edit("Mission script", func() -> void: form.apply(data))
			_report_scripts()
			return true
	)
	dialog.form.script_setup = script_setup(data)
	dialog.form.build(data, ["mission_script"], ["mission_script"])
	dialog.show()


## Edit the settings of [param pick].
func configure(pick: ScenarioPick) -> void:
	var data := editor.doc_data()
	var res := ScenarioEdits.resource_of(data, pick)
	var sections: Array = PICK_PROPS[pick.kind]
	var first: Array = sections[0][1]
	var props: Array[String] = []
	props.assign(first)
	if pick.kind == ScenarioPick.Kind.TASK:
		props.append_array(_own_props(res, TASK_INTERNAL))
	var old_id: String = res.get("id") if "id" in res else ""
	var forms: Array[PropertyForm] = []  # filled below; the callback reads it on OK
	var dialog := FormDialog.new(
		editor,
		"Configure %s" % ScenarioEdits.label(ScenarioPick.Kind.keys(), pick.kind),
		func(_form: PropertyForm) -> bool:
			editor.edit(
				"Configure",
				func() -> void:
					for f in forms:
						f.apply(res)
					if pick.kind == ScenarioPick.Kind.TRIGGER:
						_rename_trigger(data, old_id, (res as ScenarioTrigger).id)
			)
			_report_scripts()
			return true
	)
	dialog.form.script_setup = script_setup(data)
	dialog.form.build(res, props, SCRIPTS)
	for section: Array in sections.slice(1):
		var heading: String = section[0]
		var listed: Array = section[1]
		var more: Array[String] = []
		more.assign(listed)
		dialog.add_section(heading, res, more, heading != ADVANCED, SCRIPTS)
	forms.append(dialog.form)
	forms.append_array(dialog.sections)
	dialog.show()


## The scenario's weather and start time.
func weather() -> void:
	var data := editor.doc_data()
	var start := DateTimeField.new()
	start.set_text(data.start_time)
	var dialog := FormDialog.new(
		editor,
		"Weather and Time",
		func(form: PropertyForm) -> bool:
			editor.edit(
				"Weather",
				func() -> void:
					data.start_time = start.text()
					form.apply(data.weather)
			)
			return true
	)
	dialog.form.build(data.weather, ["rain", "fog_m", "wind_dir", "wind_speed_m"])
	dialog.form.add_field(
		FieldTexts.label(data, "start_time"), FieldTexts.help(data, "start_time"), start, true
	)
	dialog.show()


## The briefing: situation, mission, execution, objectives and the intel board.
func briefing() -> void:
	var data := editor.doc_data()
	var brief: Briefing = data.briefing.duplicate(true) if data.briefing else Briefing.new()
	var objectives := ResourceListField.new()
	var intel := ResourceListField.new()
	var forms: Array[PropertyForm] = []  # filled below; the callback reads it on OK
	var dialog := FormDialog.new(
		editor,
		"Briefing",
		func(_form: PropertyForm) -> bool:
			for f in forms:
				f.apply(brief)
			brief.objectives.assign(objectives.items)
			brief.intel_items.assign(intel.items)
			editor.edit("Briefing", func() -> void: data.briefing = brief)
			_report_scripts()
			return true
	)
	dialog.form.build(brief, ["title", "start_time"])
	dialog.add_section(
		"Situation", brief, ["enemy", "friendly", "attachments", "terrain", "weather"]
	)
	var mission := dialog.add_section("Mission", brief, ["mission"])
	EditorShell.section(mission.get_parent() as Container, "Objectives")
	objectives.setup(
		editor,
		brief.objectives,
		Objective.new,
		func(o: Objective) -> String: return "%s (%d)" % [o.title, o.score],
		["id", "title", "success", "score"]
	)
	mission.get_parent().add_child(objectives)
	dialog.add_section("Execution", brief, ["execution", "tasks", "coordinating"])
	dialog.add_section("Admin and logistics", brief, ["admin_logi"])
	dialog.add_section("Command and signal", brief, ["command_signal"])
	var board := dialog.add_section("Intel board", brief, ["board_texture_path"], false)
	intel.setup(
		editor,
		brief.intel_items,
		IntelItem.new,
		func(i: IntelItem) -> String: return i.title,
		["id", "title", "kind", "content_path", "board_position"]
	)
	board.get_parent().add_child(intel)
	forms.append(dialog.form)
	forms.append_array(dialog.sections)
	dialog.show()


## Radio commands the scenario adds and the triggers they fire.
func custom_commands() -> void:
	var data := editor.doc_data()
	_list_dialog(
		"Custom Commands",
		data.custom_commands,
		CustomCommand.new,
		func(c: CustomCommand) -> String: return '"%s" -> %s' % [c.keyword, c.trigger_id],
		["keyword", "additional_grammar", "trigger_id", "route_as_order"],
		func(items: Array[Resource]) -> void: data.custom_commands.assign(items)
	)


## The commanders of each side and their posture (their areas are placed on the map).
func commanders() -> void:
	var data := editor.doc_data()
	_list_dialog(
		"Commanders",
		data.commanders,
		CommanderIntent.new,
		func(c: CommanderIntent) -> String:
			return (
				"%s: %s (%d areas)"
				% [
					ScenarioEdits.label(Stance.Side.keys(), c.side),
					ScenarioEdits.label(CommanderIntent.Posture.keys(), c.posture),
					c.areas.size()
				]
			),
		["side", "posture"],
		func(items: Array[Resource]) -> void: data.commanders.assign(items)
	)


func _list_dialog(
	title: String,
	items: Array,
	make: Callable,
	title_of: Callable,
	props: Array[String],
	store: Callable
) -> void:
	var field := ResourceListField.new()
	var dialog := FormDialog.new(
		editor,
		title,
		func(_form: PropertyForm) -> bool:
			editor.edit(title, func() -> void: store.call(field.items))
			_report_scripts()
			return true
	)
	field.setup(editor, items, make, title_of, props)
	dialog.box.add_child(field)
	dialog.show()


func _report_scripts() -> void:
	var problems := script_problems(editor.doc_data())
	if not problems.is_empty():
		editor.shell.notify("%d script problem(s); first: %s" % [problems.size(), problems[0]])


static func _rename_trigger(data: ScenarioData, old_id: String, new_id: String) -> void:
	if old_id == new_id:
		return
	for c in data.custom_commands:
		if c.trigger_id == old_id:
			c.trigger_id = new_id


static func _own_props(res: Resource, skip: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for p: Dictionary in res.get_property_list():
		var usage: int = p["usage"]
		var n: String = p["name"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR:
			if not n in skip:
				out.append(n)
	return out


## [param text] is a date and time like 1983-06-21T05:30:00.
static func valid_time(text: String) -> bool:
	var d := Time.get_datetime_dict_from_datetime_string(text, false)
	return d.has("year") and Time.get_datetime_string_from_datetime_dict(d, false) == text


static func _heading(box: Container, text: String) -> void:
	EditorShell.section(box, text)
