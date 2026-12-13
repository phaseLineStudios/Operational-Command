class_name StampLayer
extends MapLayer
## Stamps (icons with an optional label) placed on the map by a scenario's drawings.

## Font size of stamp labels.
@export var label_size: int = 24

var _stamps: Array[DrawingStamp] = []
var _textures: Dictionary[String, Texture2D] = {}


## Show the visible stamps among [param drawings]; other drawing kinds are ignored.
func show_drawings(drawings: Array[ScenarioDrawing]) -> void:
	_stamps.clear()
	for d in drawings:
		var stamp := d as DrawingStamp
		if stamp and stamp.visible and _texture(stamp.texture_path):
			_stamps.append(stamp)
	_stamps.sort_custom(func(a: DrawingStamp, b: DrawingStamp) -> bool: return a.order < b.order)
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	for s in _stamps:
		var tex := _texture(s.texture_path)
		var size := tex.get_size() * s.scale
		var tint := s.modulate
		tint.a *= s.opacity
		draw_set_transform(s.position_m, deg_to_rad(s.rotation_deg))
		draw_texture_rect(tex, Rect2(-size * 0.5, size), false, tint)
		draw_set_transform(Vector2.ZERO)
		if s.label != "":
			var at := s.position_m + Vector2(size.x * 0.5 + 5.0, 0.0)
			var flags := HORIZONTAL_ALIGNMENT_LEFT
			draw_string(font, at + Vector2.ONE, s.label, flags, -1, label_size, Color.BLACK)
			draw_string(font, at, s.label, flags, -1, label_size, tint)


func _texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]
