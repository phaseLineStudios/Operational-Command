class_name TableDocuments
extends Node
## The three clipboards on the table: intel summary, radio transcript and the briefing as a
## FRAGO. Each page is drawn in its own viewport and printed onto the clipboard's paper
## (paper.gdshader); clicks on an inspected clipboard turn its pages. A turned page flips over
## the clip ([PageFlip], its page drawn in one more viewport shared by all three) and stays
## there with the others turned before it, a pile over the clip.

## Paper surface of the clipboard model.
const PAPER_SURFACE := TableProp.PAPER_SURFACE
## The clip's surface of the clipboard model.
const CLIP_SURFACE := 1
## A turned page bends this far in front of where the clip's jaw rests on the paper.
const HINGE_AHEAD_M := 0.001
## Turned pages clear the clip by this much.
const CLIP_CLEAR_M := 0.0025
## The board's surface of the clipboard model.
const BOARD_SURFACE := 0
## Transcript entries kept; older ones drop off, but hints stay.
const MAX_TRANSCRIPT := 50
## Speaker of the mission's hints (its dialogs) on the transcript.
const HINT := "HINT"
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
var _flips: Dictionary[TableProp, PageFlip] = {}  # the page turning
var _piles: Dictionary[TableProp, PageFlip] = {}  # the pages turned over, at rest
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
	_flip_face = DocumentFace.make(self)
	mission.objectives.changed.connect(_on_objective_changed)
	await get_tree().process_frame  # text is measured once laid out
	_ready_to_draw = true
	_faces[intel].show_pages(_faces[intel].paginate(intel_blocks(_briefing)))
	_draw(intel)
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
		for i in _entries.size():
			if not _entries[i].contains("[%s]" % HINT):
				_entries.remove_at(i)
				break
	_draw_transcript()


## The radio transcript's entries, oldest first.
func transcript_entries() -> PackedStringArray:
	return _entries


## The briefing as FRAGO pages in the five paragraphs (SMEAC): situation, mission with
## objective states (all pending when [param objectives] is null, before the mission),
## execution, admin and logistics, command and signal.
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
		["c. Attachments and Detachments", b.attachments],
		["d. Terrain", b.terrain],
		["e. Weather", b.weather]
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
	for part: Array in [
		["a. Concept of Operations", b.execution],
		["b. Tasks", b.tasks],
		["c. Coordinating Instructions", b.coordinating]
	]:
		if part[1] != "":
			execution.append("[b]%s:[/b]\n%s\n" % part)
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
	if b.command_signal != "":
		pages.append(PackedStringArray(["[b]5. COMMAND & SIGNAL[/b]\n", b.command_signal + "\n"]))
	return pages


## A clipboard's page: its viewport, its paper (mirrored by [param flip] so no two sheets are
## handled alike), the sheet its pages turn on and the pile they rest in.
func _make_page(prop: TableProp, flip: Vector2) -> DocumentFace:
	var face := DocumentFace.make(self)
	face.turn_sounds = turn_sounds
	face.page_changed.connect(_on_turned.bind(prop))
	prop.document_viewport = face.get_parent() as SubViewport
	var paper := face.paper(Vector4.ZERO, flip)
	var board := prop.get_node("Mesh").get_child(0) as MeshInstance3D
	board.set_surface_override_material(PAPER_SURFACE, paper)
	_flips[prop] = _sheet(board, paper)
	_piles[prop] = _sheet(board, paper)
	return face


## A sheet over [param board]'s paper hinged where its clip's jaw rests on the paper; at rest it
## is folded over the clip to the board's back ([method PageFlip.drape]).
func _sheet(board: MeshInstance3D, paper: ShaderMaterial) -> PageFlip:
	var mesh := board.mesh as ArrayMesh
	var page: PackedVector3Array = mesh.surface_get_arrays(PAPER_SURFACE)[Mesh.ARRAY_VERTEX]
	var clip: PackedVector3Array = mesh.surface_get_arrays(CLIP_SURFACE)[Mesh.ARRAY_VERTEX]
	var far := INF
	for v in page:
		far = minf(far, v.z)
	var jaw := -INF  # the front of the clip where it touches the paper
	for v in clip:
		if v.y < page[0].y + 0.003:
			jaw = maxf(jaw, v.z)
	var sheet := PageFlip.new()
	sheet.setup(board, PAPER_SURFACE, paper, PageFlip.Hinge.FAR, jaw - far + HINGE_AHEAD_M)
	var to_sheet := sheet.transform.affine_inverse()
	var over := _over_clip(clip, to_sheet)
	var edge := INF  # the board's top edge and its underside, in the sheet's frame
	var under := INF
	var board_verts: PackedVector3Array = mesh.surface_get_arrays(BOARD_SURFACE)[Mesh.ARRAY_VERTEX]
	for v in board_verts:
		var q := to_sheet * v
		edge = minf(edge, q.z)
		under = minf(under, q.y)
	sheet.set_rest(PageFlip.drape(over, edge, under, sheet.mesh.get_aabb().size.z))
	return sheet


## The way over the clip from the hinge: the upper outline of the [param clip]'s points behind
## the hinge (in the sheet's frame by [param to_sheet]) raised [constant CLIP_CLEAR_M], from the
## hinge back.
static func _over_clip(clip: PackedVector3Array, to_sheet: Transform3D) -> PackedVector2Array:
	var top: Dictionary[int, float] = {}  # 2 mm bands behind the hinge -> highest point
	for v in clip:
		var q := to_sheet * v
		if q.z < -0.0005 and q.y > 0.0:
			var band := floori(q.z / 0.002)
			top[band] = maxf(top.get(band, 0.0) as float, q.y)
	var points: Array[Vector2] = [Vector2.ZERO]
	for band in top:
		points.append(Vector2(band * 0.002, top[band]))
	points.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var hull: Array[Vector2] = []  # upper hull, back to front
	for p in points:
		while hull.size() >= 2 and (hull[-1] - hull[-2]).cross(p - hull[-2]) >= 0.0:
			hull.pop_back()
		hull.append(p)
	hull.reverse()
	var out := PackedVector2Array([Vector2.ZERO])
	for i in range(1, hull.size()):
		out.append(hull[i] + Vector2(0.0, CLIP_CLEAR_M))
	return out


## [param prop]'s page was turned from [param from] to [param page]: the page that leaves is
## turned over the clip onto the pile; turning back, the pile's top page comes back down.
func _on_turned(page: int, from: int, prop: TableProp) -> void:
	var flip := _flips[prop]
	if flip.busy or not prop.is_inspecting():
		_draw(prop)
		return
	var forward := page > from
	_flip_face.show_pages(_faces[prop].pages(), from if forward else page)
	_flip_face.draw()
	await RenderingServer.frame_post_draw  # the sheet's page is drawn
	if forward:
		_faces[prop].draw()  # the new page is already under the lifting sheet
		await flip.turn(_flip_face.texture(), true)
		_draw(prop)  # onto the pile
		flip.done()
		return
	if page == 0:
		_piles[prop].done()  # its last page is coming back
	await flip.turn(_flip_face.texture(), false)
	_draw(prop)
	await RenderingServer.frame_post_draw
	flip.done()


func _draw_transcript() -> void:
	if not _ready_to_draw:
		return
	var face := _faces[transcript]
	var blocks := PackedStringArray([TRANSCRIPT_HEADER])
	if _entries.is_empty():
		blocks.append("[i]No communications recorded.[/i]")
	for i in range(_entries.size() - 1, -1, -1):  # newest on top of the first page
		blocks.append(_entries[i])
	face.show_pages(face.paginate(blocks), face.page)
	_draw(transcript)


func _draw_briefing() -> void:
	if not _ready_to_draw:
		return
	var face := _faces[briefing]
	var pages := PackedStringArray()
	for section in briefing_pages(_briefing, _mission.objectives):
		pages.append_array(face.paginate(section))
	face.show_pages(pages, face.page)
	_draw(briefing)


## Draw [param prop]'s page; the pile over its clip shows when pages are turned over.
func _draw(prop: TableProp) -> void:
	_faces[prop].draw()
	if _faces[prop].page > 0:
		_piles[prop].rest()
	else:
		_piles[prop].done()


func _on_objective_changed(_id: String, _state: MissionObjectives.State) -> void:
	_draw_briefing()
