class_name TableDocuments
extends Node
## The three clipboards on the table: intel summary, radio transcript and the briefing as a
## FRAGO. Each page is drawn in its own viewport and shown on the clipboard's paper; clicks on
## an inspected clipboard reach its page buttons.

## Paper surface of the clipboard model.
const PAPER_SURFACE := TableProp.PAPER_SURFACE
## Page viewport size in pixels.
const PAGE_PX := 2048
## Transcript entries kept; older ones drop off.
const MAX_TRANSCRIPT := 50
const DOCUMENT_FACE := preload("res://ui/table/documents/document_face.tscn")
const INTEL_HEADER := "[center][b]INTELLIGENCE SUMMARY[/b][/center]\n"
## Width of intel images on the page, in page pixels.
const INTEL_IMAGE_PX := 1400
const TRANSCRIPT_HEADER := "[center][b]RADIO TRANSCRIPT[/b]\nMission Communications Log[/center]\n"
const OBJECTIVE_MARKS: Dictionary[MissionObjectives.State, String] = {
	MissionObjectives.State.PENDING: "[   ]",
	MissionObjectives.State.SUCCESS: "[✓]",
	MissionObjectives.State.FAILED: "[✗]",
}

@export var intel: TableProp
@export var transcript: TableProp
@export var briefing: TableProp
## Played at random when a page is turned.
@export var turn_sounds: Array[AudioStream] = []

var _faces: Dictionary[TableProp, DocumentFace] = {}
var _entries := PackedStringArray()
var _mission: Mission
var _briefing: Briefing
var _ready_to_draw := false


## Show [param mission]'s documents with its [param p_briefing]; the transcript fills as
## [method add_transcript] is called.
func show_mission(mission: Mission, p_briefing: Briefing) -> void:
	_mission = mission
	_briefing = p_briefing
	for prop: TableProp in [intel, transcript, briefing]:
		_faces[prop] = _make_page(prop)
	mission.objectives.changed.connect(_on_objective_changed)
	await get_tree().process_frame  # text is measured once laid out
	_ready_to_draw = true
	_faces[intel].show_pages(_faces[intel].paginate(intel_blocks(_briefing)))
	_redraw(_faces[intel].get_parent() as SubViewport)
	_draw_transcript()
	_draw_briefing()


## The intel summary: [param b]'s intel items in board order, each a title over its text or
## picture.
static func intel_blocks(b: Briefing) -> PackedStringArray:
	var blocks := PackedStringArray([INTEL_HEADER])
	var items: Array[IntelItem] = b.intel_items if b else []
	if items.is_empty():
		blocks.append("[i]No intelligence items available.[/i]")
	for item in items:
		var body := "[i]Item missing.[/i]"
		if item.kind == IntelItem.Kind.IMAGE and ResourceLoader.exists(item.content_path):
			body = "[center][img width=%d]%s[/img][/center]" % [INTEL_IMAGE_PX, item.content_path]
		elif item.kind == IntelItem.Kind.DOCUMENT and FileAccess.file_exists(item.content_path):
			body = FileAccess.get_file_as_string(item.content_path).strip_edges()
		else:
			Log.warn("documents", "intel item '%s' has no file '%s'" % [item.id, item.content_path])
		blocks.append("[b]%s[/b]\n%s\n" % [item.title.to_upper(), body])
	return blocks


## Log [param text] said by [param speaker] at the current mission time.
func add_transcript(speaker: String, text: String) -> void:
	var t := int(_mission.world.time_s) if _mission else 0
	_entries.append("[b]%02d:%02d[/b] [%s]\n%s\n" % [t / 60, t % 60, speaker, text])
	if _entries.size() > MAX_TRANSCRIPT:
		_entries.remove_at(0)
	_draw_transcript()


## The briefing as FRAGO pages: situation, mission with objective states (all pending when
## [param objectives] is null, before the mission), execution and admin.
static func briefing_pages(b: Briefing, objectives: MissionObjectives) -> Array[PackedStringArray]:
	if b == null:
		return [PackedStringArray(["[center][b]NO BRIEFING AVAILABLE[/b][/center]"])]
	var situation := PackedStringArray(
		["[center][b]FRAGMENTARY ORDER (FRAGO)[/b][/center]\n[center]%s[/center]\n" % b.title]
	)
	situation.append("[b]1. SITUATION[/b]\n")
	for part: Array in [
		["a. Enemy Forces", b.enemy],
		["b. Friendly Forces", b.friendly],
		["c. Terrain", b.terrain],
		["d. Weather", b.weather]
	]:
		if part[1] != "":
			situation.append("[b]%s:[/b]\n%s\n" % part)
	var mission := PackedStringArray(["[b]2. MISSION[/b]\n"])
	if b.mission != "":
		mission.append(b.mission + "\n")
	if not b.objectives.is_empty():
		mission.append("[b]Objectives:[/b]")
		for o in b.objectives:
			var state := objectives.state(o.id) if objectives else MissionObjectives.State.PENDING
			mission.append("%s %s" % [OBJECTIVE_MARKS[state], o.title])
	var execution := PackedStringArray(["[b]3. EXECUTION[/b]\n"])
	if b.execution != "":
		execution.append(b.execution + "\n")
	var pages: Array[PackedStringArray] = [situation, mission, execution]
	var h_hour := "[b]H-Hour:[/b] %s" % b.start_time if b.start_time != "" else ""
	if b.admin_logi != "":
		var admin := PackedStringArray(
			["[b]4. ADMINISTRATION & LOGISTICS[/b]\n", b.admin_logi + "\n"]
		)
		if h_hour != "":
			admin.append(h_hour)
		pages.append(admin)
	elif h_hour != "":
		execution.append(h_hour)
	return pages


func _make_page(prop: TableProp) -> DocumentFace:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(PAGE_PX, PAGE_PX)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_2d = Viewport.MSAA_2X
	add_child(viewport)
	var face: DocumentFace = DOCUMENT_FACE.instantiate()
	face.turn_sounds = turn_sounds
	viewport.add_child(face)
	face.page_changed.connect(_redraw.bind(viewport).unbind(1))
	prop.document_viewport = viewport
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = viewport.get_texture()
	paper.roughness = 1.0  # no glare on the text
	for child in prop.get_node("Mesh").get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).set_surface_override_material(PAPER_SURFACE, paper)
	return face


func _draw_transcript() -> void:
	if not _ready_to_draw:
		return
	var face := _faces[transcript]
	var following := face.page == face.page_count() - 1
	var blocks := PackedStringArray([TRANSCRIPT_HEADER])
	if _entries.is_empty():
		blocks.append("[i]No communications recorded.[/i]")
	blocks.append_array(_entries)
	face.show_pages(face.paginate(blocks), -1 if following else face.page)
	_redraw(face.get_parent() as SubViewport)


func _draw_briefing() -> void:
	if not _ready_to_draw:
		return
	var face := _faces[briefing]
	var pages := PackedStringArray()
	for section in briefing_pages(_briefing, _mission.objectives):
		pages.append_array(face.paginate(section))
	face.show_pages(pages, face.page)
	_redraw(face.get_parent() as SubViewport)


func _redraw(viewport: SubViewport) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _on_objective_changed(_id: String, _state: MissionObjectives.State) -> void:
	_draw_briefing()
