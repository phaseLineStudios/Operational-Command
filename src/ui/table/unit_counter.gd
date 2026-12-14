class_name UnitCounter
extends TableProp
## A NATO-symbol counter to mark a unit on the map. Call [method setup] before adding it to the
## tree; its face (background in the affiliation's colour, symbol and callsign) is drawn once
## and shared by every counter that looks the same.

## The face is drawn and on the counter.
signal face_ready

## Counter colour per affiliation (friendly counters are the player's own grey).
const COLORS: Dictionary[MilSymbol.Affiliation, Color] = {
	MilSymbol.Affiliation.FRIEND: Color(0.612, 0.682, 0.722),
	MilSymbol.Affiliation.ENEMY: Color(0.898, 0.212, 0.224),
	MilSymbol.Affiliation.NEUTRAL: Color(0.667, 1.0, 0.667),
	MilSymbol.Affiliation.UNKNOWN: Color(1.0, 1.0, 0.502),
}
## Faces kept for reuse.
const FACE_CACHE_SIZE := 128

static var _faces: Dictionary[String, Texture2D] = {}

var affiliation := MilSymbol.Affiliation.FRIEND
var kind := UnitData.Kind.INFANTRY
var size := UnitData.Size.COMPANY
var callsign := "ALPHA"

@onready var _renderer: SubViewport = $FaceRenderer


## What the counter shows; call before it enters the tree.
func setup(
	p_affiliation: MilSymbol.Affiliation,
	p_kind: UnitData.Kind,
	p_size: UnitData.Size,
	p_callsign: String
) -> void:
	affiliation = p_affiliation
	kind = p_kind
	size = p_size
	callsign = p_callsign


func _ready() -> void:
	super()
	var color := COLORS[affiliation]
	var face := await _face(color)
	var mesh := $Mesh.get_node("unit_counter") as MeshInstance3D
	var body := StandardMaterial3D.new()
	body.albedo_color = color
	mesh.set_surface_override_material(0, body)
	var front: StandardMaterial3D = (
		preload("res://assets/models/unit_counter/UnitCounterFace.material").duplicate()
	)
	front.albedo_texture = face
	mesh.set_surface_override_material(1, front)
	face_ready.emit()


func _face(color: Color) -> Texture2D:
	var key := "%d:%d:%d:%s" % [affiliation, kind, size, callsign]
	if not _faces.has(key):
		var symbol := MilSymbol.new()
		symbol.affiliation = affiliation
		symbol.kind = kind
		symbol.size = size
		symbol.style = MilSymbol.Style.OUTLINE
		(%Symbol as TextureRect).texture = symbol.texture(512)
		(%Callsign as Label).text = callsign
		var panel: StyleBoxFlat = (
			(%Background as PanelContainer).get_theme_stylebox("panel").duplicate()
		)
		panel.bg_color = color
		(%Background as PanelContainer).add_theme_stylebox_override("panel", panel)
		_renderer.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := _renderer.get_texture().get_image()
		if img == null or img.is_empty():  # nothing renders without a GPU (headless)
			_renderer.queue_free()
			return symbol.texture(512)
		img.generate_mipmaps()
		if _faces.size() >= FACE_CACHE_SIZE:
			_faces.erase(_faces.keys()[0])
		_faces[key] = ImageTexture.create_from_image(img)
	_renderer.queue_free()
	return _faces[key]
