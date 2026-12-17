class_name TableDocuments
extends Node
## The three clipboards on the table: intel summary, radio transcript and the briefing as a
## FRAGO. Each page is drawn in its own viewport and printed onto the clipboard's paper
## (paper.gdshader); clicks on an inspected clipboard turn its pages, and a turned page flips over
## the clip ([PageFlip]) drawn in one more viewport shared by all three.

## Paper surface of the clipboard model.
const PAPER_SURFACE := TableProp.PAPER_SURFACE
## Page viewport size in pixels.
const PAGE_PX := 2048
## Transcript entries kept; older ones drop off.
const MAX_TRANSCRIPT := 50
const DOCUMENT_FACE := preload("res://ui/table/documents/document_face.tscn")
const PAPER_SHADER := preload("res://ui/table/documents/paper.gdshader")
const PAPER_ALBEDO := preload("res://assets/textures/paper/paper_diff.png")
const PAPER_NORMAL := preload("res://assets/textures/paper/paper_nor.png")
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
var _flips: Dictionary[TableProp, PageFlip] = {}
var _flip_face: DocumentFace  # draws the page a flip carries
var _entries := PackedStringArray()
var _mission: Mission
var _briefing: Briefing
var _ready_to_draw := false


## Show [param mission]'s documents with its [param p_briefing]; the transcript fills as
## [method add_transcript] is called.
func show_mission(mission: Mission, p_briefing: Briefing) -> void:
	_mission = mission
	_briefing = p_briefing
	var sheets: Array[TableProp] = [intel, transcript, briefing]
	for i in sheets.size():
		_faces[sheets[i]] = _make_page(sheets[i], Vector2(i % 2, floori(i / 2.0)))
	_flip_face = _make_viewport()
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


## A clipboard's page: its viewport, its paper (mirrored by [param flip] so no two sheets are
## handled alike) and the sheet its turned pages flip on.
func _make_page(prop: TableProp, flip: Vector2) -> DocumentFace:
	var face := _make_viewport()
	var viewport := face.get_parent() as SubViewport
	face.turn_sounds = turn_sounds
	face.page_changed.connect(_on_turned.bind(prop))
	prop.document_viewport = viewport
	var paper := ShaderMaterial.new()
	paper.shader = PAPER_SHADER
	paper.set_shader_parameter(&"page", viewport.get_texture())
	paper.set_shader_parameter(&"paper_albedo", PAPER_ALBEDO)
	paper.set_shader_parameter(&"paper_normal", PAPER_NORMAL)
	paper.set_shader_parameter(&"paper_flip", flip)
	for child in prop.get_node("Mesh").get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).set_surface_override_material(PAPER_SURFACE, paper)
			_flips[prop] = PageFlip.new()
			_flips[prop].setup(child as MeshInstance3D, PAPER_SURFACE, paper)
	return face


func _make_viewport() -> DocumentFace:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(PAGE_PX, PAGE_PX)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_2d = Viewport.MSAA_2X
	add_child(viewport)
	var face: DocumentFace = DOCUMENT_FACE.instantiate()
	viewport.add_child(face)
	return face


## [param prop]'s page was turned from [param from] to [param page]: the page that leaves (or,
## turning back, the one that returns) is drawn on the flip sheet and turned over the clip.
func _on_turned(page: int, from: int, prop: TableProp) -> void:
	var viewport := prop.document_viewport
	var flip := _flips.get(prop) as PageFlip
	if flip == null or flip.busy or not prop.is_inspecting():
		_redraw(viewport)
		return
	var forward := page > from
	_flip_face.show_pages(_faces[prop].pages(), from if forward else page)
	_redraw(_flip_face.get_parent() as SubViewport)
	await RenderingServer.frame_post_draw  # the sheet's page is drawn
	var sheet := (_flip_face.get_parent() as SubViewport).get_texture()
	if forward:
		_redraw(viewport)  # the new page is already under the lifting sheet
		await flip.turn(sheet, true)
		flip.done()
		return
	await flip.turn(sheet, false)
	_redraw(viewport)
	await RenderingServer.frame_post_draw
	flip.done()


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
