class_name DocumentFace
extends PanelContainer
## One clipboard page as drawn into its viewport: typewritten rich text and, when there is more
## than one page, "Page n of m" at its foot. A left-click on it turns to the next page, a
## right-click back.

## The page shown changed by turning, from [param from] (the texture needs drawing again).
signal page_changed(page: int, from: int)

## Size of the page layout, in pixels.
const LAYOUT_PX := 2048
const SCENE := "res://ui/table/documents/document_face.tscn"
const PAPER_SHADER := preload("res://ui/table/documents/paper.gdshader")
const PAPER_ALBEDO := preload("res://assets/textures/paper/paper_diff.png")
const PAPER_NORMAL := preload("res://assets/textures/paper/paper_nor.png")

## Played at random when a page is turned.
@export var turn_sounds: Array[AudioStream] = []

## The page shown, from 0.
var page := 0

var _pages := PackedStringArray([""])
var _sound := AudioStreamPlayer.new()

@onready var _text: RichTextLabel = %PaperContent
@onready var _indicator: Label = %PageIndicator


func _ready() -> void:
	_sound.bus = &"SFX"
	add_child(_sound)
	_show()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		turn(1 if mb.button_index == MOUSE_BUTTON_LEFT else -1)
		accept_event()


## A page in a new viewport of [param px] pixels (the layout drawn smaller if under
## [constant LAYOUT_PX]) under [param owner]; it draws when asked ([method draw]).
static func make(owner: Node, px := LAYOUT_PX) -> DocumentFace:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(px, px)
	if px != LAYOUT_PX:
		viewport.size_2d_override = Vector2i(LAYOUT_PX, LAYOUT_PX)
		viewport.size_2d_override_stretch = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_2d = Viewport.MSAA_2X
	owner.add_child(viewport)
	var face: DocumentFace = (load(SCENE) as PackedScene).instantiate()
	viewport.add_child(face)
	return face


## Paper printed with this page (paper.gdshader), the page at [param page_rect] in the mesh's
## UV (zero keeps the shader's clipboard default), the paper mirrored by [param flip].
func paper(page_rect := Vector4.ZERO, flip := Vector2.ZERO) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAPER_SHADER
	m.set_shader_parameter(&"page", texture())
	m.set_shader_parameter(&"paper_albedo", PAPER_ALBEDO)
	m.set_shader_parameter(&"paper_normal", PAPER_NORMAL)
	m.set_shader_parameter(&"paper_flip", flip)
	if page_rect != Vector4.ZERO:
		m.set_shader_parameter(&"page_rect", page_rect)
	return m


## The page as drawn.
func texture() -> ViewportTexture:
	return (get_parent() as SubViewport).get_texture()


## Draw the page again (once).
func draw() -> void:
	(get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


## Pages joining [param blocks] (BBCode, one or more lines each), as many to a page as fit; a
## block is never split, one too long for a page gets a page of its own. Lays the text out
## once, so call it after the face has been in a drawn tree for a frame.
func paginate(blocks: PackedStringArray) -> PackedStringArray:
	if blocks.is_empty():
		return PackedStringArray([""])
	_text.text = "\n".join(blocks)
	var tops := PackedFloat32Array()
	var paragraph := 0
	for b in blocks:
		tops.append(_text.get_paragraph_offset(paragraph))
		paragraph += b.count("\n") + 1
	tops.append(_text.get_content_height())
	var pages := PackedStringArray()
	for run in page_runs(tops, _text.size.y):
		pages.append("\n".join(blocks.slice(run.x, run.y)))
	_text.text = _pages[page]
	return pages


## Show [param pages], at [param at] (clamped; -1 for the last).
func show_pages(pages: PackedStringArray, at := 0) -> void:
	_pages = pages if not pages.is_empty() else PackedStringArray([""])
	page = clampi(at if at >= 0 else _pages.size() - 1, 0, _pages.size() - 1)
	_show()


## Pages held.
func page_count() -> int:
	return _pages.size()


## The pages held (BBCode each).
func pages() -> PackedStringArray:
	return _pages


## Turn [param by] pages, if there are any that way.
func turn(by: int) -> void:
	var to := clampi(page + by, 0, _pages.size() - 1)
	if to == page:
		return
	var from := page
	page = to
	_show()
	if not turn_sounds.is_empty():
		_sound.stream = turn_sounds.pick_random()
		_sound.play()
	page_changed.emit(page, from)


## Block runs [first, end) that fit [param page_height], given each block's top and, last, the
## bottom of the text ([param tops]).
static func page_runs(tops: PackedFloat32Array, page_height: float) -> Array[Vector2i]:
	var runs: Array[Vector2i] = []
	var first := 0
	var blocks := tops.size() - 1
	while first < blocks:
		var end := first + 1  # always at least one block
		while end < blocks and tops[end + 1] - tops[first] <= page_height:
			end += 1
		runs.append(Vector2i(first, end))
		first = end
	return runs


func _show() -> void:
	if not is_node_ready():
		return
	_text.text = _pages[page]
	_indicator.visible = _pages.size() > 1
	_indicator.text = "Page %d of %d" % [page + 1, _pages.size()]
