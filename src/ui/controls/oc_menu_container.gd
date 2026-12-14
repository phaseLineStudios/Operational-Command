@tool
class_name OCMenuContainer
extends PanelContainer
## A menu panel in the house style: dark fill, a bordered grid inset by [member padding], and
## film grain on top.

## Space around the grid in pixels (left, top, right, bottom).
@export var padding := Vector4i(25, 25, 25, 25)
## Space between the border and the content in pixels (left, top, right, bottom).
@export var inner_padding := Vector4i(5, 5, 5, 5)

@export_group("Border")
## Border width in pixels per side (left, top, right, bottom).
@export var border_width := Vector4i(2, 2, 2, 2)
@export var border_color := Color(0.224, 0.255, 0.271, 1.0)

@export_group("Grid")
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable/Disable Grid") var grid_enabled := true
## Grid cell size in pixels.
@export var cell_size := Vector2(60, 60)
@export var line_color := Color(0.106, 0.122, 0.137, 0.55)

@export_group("Noise Overlay")
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "Enable/Disable noise overlay") var noise_enabled := true
@export_range(0.0, 1.0) var noise_opacity := 0.02
## Size of one grain in pixels.
@export var noise_grain := 1.0
@export var noise_seed := 0


func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.067, 0.082, 0.098)
	sb.content_margin_left = padding.x + inner_padding.x
	sb.content_margin_top = padding.y + inner_padding.y
	sb.content_margin_right = padding.z + inner_padding.z
	sb.content_margin_bottom = padding.w + inner_padding.w
	add_theme_stylebox_override(&"panel", sb)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var tl := Vector2(padding.x, padding.y)
	var inner := size - Vector2(padding.x + padding.z, padding.y + padding.w)
	if grid_enabled:
		for i in ceili(inner.x / cell_size.x) + 1:
			var x := tl.x + i * cell_size.x
			draw_line(Vector2(x, tl.y), Vector2(x, tl.y + inner.y), line_color)
		for j in ceili(inner.y / cell_size.y) + 1:
			var y := tl.y + j * cell_size.y
			draw_line(Vector2(tl.x, y), Vector2(tl.x + inner.x, y), line_color)
	var tr := tl + Vector2(inner.x, 0)
	var bl := tl + Vector2(0, inner.y)
	draw_line(tl, bl, border_color, border_width.x)
	draw_line(tl, tr, border_color, border_width.y)
	draw_line(tr, tl + inner, border_color, border_width.z)
	draw_line(bl, tl + inner, border_color, border_width.w)
	if noise_enabled:
		FilmGrain.draw(self, size, noise_seed, noise_opacity, noise_grain)
