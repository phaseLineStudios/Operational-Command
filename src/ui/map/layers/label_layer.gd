class_name LabelLayer
extends MapLayer
## Place names and other map text, centred on their position in a paper halo, above every
## other feature (z_index in terrain_map.tscn).

## Text colour.
@export var text_color: Color = Color(0.27451, 0.219608, 0.219608)

var _labels: Array[TerrainLabel] = []


func _rebuild() -> void:
	_labels.clear()
	if model == null:
		return
	for l in model.data.labels:
		if l.text != "" and model.contains(l.pos):
			_labels.append(l)
	_labels.sort_custom(func(a: TerrainLabel, b: TerrainLabel) -> bool: return a.z < b.z)


func _draw() -> void:
	var font := get_theme_default_font()
	for l in _labels:
		var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.size).x
		var baseline := Vector2(-w * 0.5, font.get_ascent(l.size) - font.get_height(l.size) * 0.5)
		draw_set_transform(l.pos, deg_to_rad(l.rot))
		draw_halo_text(self, font, baseline, l.text, l.size, text_color)
	draw_set_transform(Vector2.ZERO)
