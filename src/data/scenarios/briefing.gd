class_name Briefing
extends Resource
## The pre-mission order (situation, mission, execution, admin) and intel board.

@export var id: String = ""
@export var title: String = ""

@export_group("Situation")
@export_multiline var enemy: String = ""
@export_multiline var friendly: String = ""
## Units attached to or detached from the player's force.
@export_multiline var attachments: String = ""
@export_multiline var terrain: String = ""
@export_multiline var weather: String = ""
## Start time as written in the order, e.g. "0530 local".
@export var start_time: String = ""

@export_group("Mission")
@export_multiline var mission: String = ""
@export var objectives: Array[Objective] = []

@export_group("Execution and admin")
## Concept of operations; BBCode.
@export_multiline var execution: String = ""
## Tasks to the player's units; BBCode.
@export_multiline var tasks: String = ""
## Coordinating instructions: timings, boundaries, rules of engagement; BBCode.
@export_multiline var coordinating: String = ""
## Administration and logistics notes; BBCode.
@export_multiline var admin_logi: String = ""
## Command and signal: headquarters, succession, frequencies, call signs, recognition
## signals; BBCode.
@export_multiline var command_signal: String = ""

@export_group("Intel board")
## Background texture of the intel board; empty uses the default board.
@export_file("*.png", "*.jpg") var board_texture_path: String = ""
@export var intel_items: Array[IntelItem] = []


## The objective with [param objective_id], or null.
func find_objective(objective_id: String) -> Objective:
	for o in objectives:
		if o.id == objective_id:
			return o
	return null


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"situation":
		{
			"enemy": enemy,
			"friendly": friendly,
			"attachments": attachments,
			"terrain": terrain,
			"weather": weather,
			"start_time": start_time,
		},
		"mission":
		{
			"statement": mission,
			"objectives": objectives.map(func(o: Objective) -> Dictionary: return o.to_dict()),
		},
		"execution": execution,
		"tasks": tasks,
		"coordinating_instructions": coordinating,
		"admin_logi": admin_logi,
		"command_signal": command_signal,
		"intel_board":
		{
			"board_texture_path": board_texture_path,
			"items": intel_items.map(func(i: IntelItem) -> Dictionary: return i.to_dict()),
		},
	}


static func from_dict(r: DictReader) -> Briefing:
	var b := Briefing.new()
	b.id = r.string("id")
	b.title = r.string("title")
	var sit := r.child("situation")
	b.enemy = sit.string("enemy")
	b.friendly = sit.string("friendly")
	b.attachments = sit.string("attachments")
	b.terrain = sit.string("terrain")
	b.weather = sit.string("weather")
	b.start_time = sit.string("start_time")
	var mis := r.child("mission")
	b.mission = mis.string("statement")
	for o in mis.children("objectives"):
		b.objectives.append(Objective.from_dict(o))
	b.execution = r.string("execution")
	b.tasks = r.string("tasks")
	b.coordinating = r.string("coordinating_instructions")
	b.admin_logi = r.string("admin_logi")
	b.command_signal = r.string("command_signal")
	var board := r.child("intel_board")
	b.board_texture_path = board.string("board_texture_path")
	for i in board.children("items"):
		b.intel_items.append(IntelItem.from_dict(i))
	return b
