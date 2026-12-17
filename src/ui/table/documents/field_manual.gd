class_name FieldManual
extends TableProp
## The field reference book on the table: hold it up (double-click) and it opens on the guide in
## [constant GUIDE_PATH]; a left-click on it turns a leaf on, a right-click back; put down, it
## closes. Its two open pages are drawn in viewports and printed on the book like the clipboards'
## pages, and a turned leaf flips over the spine ([PageFlip]) with its next page on its back.
##
## Spread [member spread] shows page 2n - 1 on the left (the inside of the cover for the first)
## and page 2n on the right. Each chapter of the guide starts a new page.

## The guide: { "chapters": [ { "blocks": [BBCode, ...] }, ... ] }.
const GUIDE_PATH := "res://data/guide/field_guide.json"
## The page surface of the book's "Body" (right page) and "Cover" (left page) parts.
const PAGE_SURFACE := 2
## Where a page lies in its viewport (field_manual.gltf's PAGE_RECT).
const PAGE_RECT := Vector4(0.1178, 0.0017, 0.7644, 0.9966)
## A page's viewport, drawn at half the clipboards' size: the book's pages are small on screen.
const PAGE_PX := 1024
const DOCUMENT_FACE := preload("res://ui/table/documents/document_face.tscn")
const PAPER_SHADER := preload("res://ui/table/documents/paper.gdshader")
const PAPER_ALBEDO := preload("res://assets/textures/paper/paper_diff.png")
const PAPER_NORMAL := preload("res://assets/textures/paper/paper_nor.png")

## Seconds the cover takes to open or close.
@export var open_s := 0.5
## Played at random when a leaf is turned.
@export var turn_sounds: Array[AudioStream] = []

## The open spread, from 0.
var spread := 0

var _pages := PackedStringArray()
var _left: DocumentFace
var _right: DocumentFace
var _leaf_front: DocumentFace  # the leaf being turned: its right-hand side
var _leaf_back: DocumentFace  # and its left-hand side
var _flip: PageFlip
var _cover: Node3D
var _turn_sound: AudioStreamPlayer3D


func _ready() -> void:
	super()
	_cover = get_node("Mesh/Cover")
	var body := get_node("Mesh/Body") as MeshInstance3D
	_left = _make_face()
	_right = _make_face()
	_leaf_front = _make_face()
	_leaf_back = _make_face()
	(_cover as MeshInstance3D).set_surface_override_material(PAGE_SURFACE, _paper(_left))
	var right := _paper(_right)
	body.set_surface_override_material(PAGE_SURFACE, right)
	_flip = PageFlip.new()
	_flip.setup(body, PAGE_SURFACE, right, PageFlip.Hinge.LEFT)
	_turn_sound = AudioStreamPlayer3D.new()
	_turn_sound.bus = &"SFX"
	add_child(_turn_sound)
	await get_tree().process_frame  # text is measured once laid out
	_pages = paginate(_left, load_guide())
	_show_spread()


## Pages of [param chapters] (each a list of BBCode blocks) laid out on [param face]; each
## chapter starts a page.
static func paginate(face: DocumentFace, chapters: Array[PackedStringArray]) -> PackedStringArray:
	var pages := PackedStringArray()
	for blocks in chapters:
		pages.append_array(face.paginate(blocks))
	return pages


## The guide's chapters; a single page saying so if the file cannot be read.
static func load_guide() -> Array[PackedStringArray]:
	var chapters: Array[PackedStringArray] = []
	var read := JsonFile.read(GUIDE_PATH)
	if read.ok:
		for c: Variant in read.data.get("chapters", []):
			var blocks := PackedStringArray()
			for b: Variant in (c as Dictionary).get("blocks", []):
				blocks.append(str(b))
			chapters.append(blocks)
	if chapters.is_empty():
		Log.warn("ui", "field manual: cannot read %s" % GUIDE_PATH)
		chapters.append(PackedStringArray(["[center]This copy is missing its pages.[/center]"]))
	return chapters


## Spreads in the book.
func spread_count() -> int:
	return floori(_pages.size() / 2.0) + 1


## Turn [param by] leaves (one at a time is animated), if there are any that way.
func turn(by: int) -> void:
	var to := clampi(spread + by, 0, spread_count() - 1)
	if to == spread or _flip.busy:
		return
	var from := spread
	spread = to
	if not turn_sounds.is_empty():
		_turn_sound.stream = turn_sounds.pick_random()
		_turn_sound.play()
	if not is_inspecting() or absi(to - from) > 1:
		_show_spread()
		return
	var forward := to > from
	# the leaf: its right side is the right page of the earlier spread, its left side the left
	# page of the later one
	var earlier := mini(from, to)
	_print(_leaf_front, 2 * earlier)
	_print(_leaf_back, 2 * earlier + 1)
	await RenderingServer.frame_post_draw
	if forward:
		_print(_right, 2 * spread)  # under the lifting leaf
	else:
		_print(_left, 2 * spread - 1)  # under the leaf coming back
	await _flip.turn(_texture(_leaf_front), forward, _texture(_leaf_back))
	_show_spread()
	await RenderingServer.frame_post_draw
	_flip.done()


## Hold it up and open it.
func start_inspect(camera: Camera3D) -> void:
	super(camera)
	_swing(PI)


## Close it and put it back.
func end_inspect() -> void:
	super()
	_swing(0.0)


## Clicks on the open book turn its leaves; the rest is as for any prop held up.
func handle_inspect_input(event: InputEvent) -> bool:
	var mb := event as InputEventMouseButton
	if (
		is_inspecting()
		and mb
		and mb.pressed
		and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
		and _on_open_book(mb.position)
	):
		turn(1 if mb.button_index == MOUSE_BUTTON_LEFT else -1)
		return true
	return super(event)


## The ray through [param screen] meets the open book (both pages; the left one lies outside
## the closed book's collision box).
func _on_open_book(screen: Vector2) -> bool:
	var cam := _inspect_camera
	var page := Plane(global_basis.y.normalized(), global_position)
	var hit: Variant = page.intersects_ray(
		cam.project_ray_origin(screen), cam.project_ray_normal(screen)
	)
	if hit == null:
		return false
	var local := to_local(hit as Vector3)
	var hinge := _cover.position.x
	return absf(local.z) < 0.08 and local.x > hinge - 0.12 and local.x < hinge + 0.12


func _swing(angle: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_cover, "rotation:z", angle, open_s)


func _show_spread() -> void:
	_print(_left, 2 * spread - 1)
	_print(_right, 2 * spread)


## Show page [param index] (blank outside the book) on [param face] and draw it.
func _print(face: DocumentFace, index: int) -> void:
	if index >= 0 and index < _pages.size():
		face.show_pages(_pages, index)
	else:
		face.show_pages(PackedStringArray([""]))
	(face.get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


func _make_face() -> DocumentFace:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(PAGE_PX, PAGE_PX)
	viewport.size_2d_override = Vector2i(2048, 2048)  # the clipboards' page layout, drawn smaller
	viewport.size_2d_override_stretch = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_2d = Viewport.MSAA_2X
	add_child(viewport)
	var face: DocumentFace = DOCUMENT_FACE.instantiate()
	viewport.add_child(face)
	return face


func _texture(face: DocumentFace) -> Texture2D:
	return (face.get_parent() as SubViewport).get_texture()


func _paper(face: DocumentFace) -> ShaderMaterial:
	var paper := ShaderMaterial.new()
	paper.shader = PAPER_SHADER
	paper.set_shader_parameter(&"page", _texture(face))
	paper.set_shader_parameter(&"paper_albedo", PAPER_ALBEDO)
	paper.set_shader_parameter(&"paper_normal", PAPER_NORMAL)
	paper.set_shader_parameter(&"page_rect", PAGE_RECT)
	return paper
