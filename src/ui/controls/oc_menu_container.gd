@tool
class_name OCMenuContainer
extends PanelContainer
## A menu panel in the house style: dark fill, a bordered grid inset by [member padding], and
## film grain on top. A theme with colours under the [code]OCMenuContainer[/code] type
## ([code]background[/code], [code]border[/code], [code]grid[/code], [code]caption[/code]) sets
## them in place of the exported ones.

## Space around the grid in pixels (left, top, right, bottom).
@export var padding := Vector4i(25, 25, 25, 25)
## Space between the border and the content in pixels (left, top, right, bottom).
@export var inner_padding := Vector4i(5, 5, 5, 5)
## Text set into the top border at the left, e.g. the screen's name.
@export var caption := "":
	set(v):
		caption = v
		queue_redraw()
## Text set into the top border at the right.
@export var caption_right := "":
	set(v):
		caption_right = v
		queue_redraw()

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
	sb.bg_color = _color(&"background", Color(0.067, 0.082, 0.098))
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
	var grid := _color(&"grid", line_color)
	var border := _color(&"border", border_color)
	if grid_enabled:
		for i in ceili(inner.x / cell_size.x) + 1:
			var x := tl.x + i * cell_size.x
			draw_line(Vector2(x, tl.y), Vector2(x, tl.y + inner.y), grid)
		for j in ceili(inner.y / cell_size.y) + 1:
			var y := tl.y + j * cell_size.y
			draw_line(Vector2(tl.x, y), Vector2(tl.x + inner.x, y), grid)
	var tr := tl + Vector2(inner.x, 0)
	var bl := tl + Vector2(0, inner.y)
	draw_line(tl, bl, border, border_width.x)
	draw_line(tl, tr, border, border_width.y)
	draw_line(tr, tl + inner, border, border_width.z)
	draw_line(bl, tl + inner, border, border_width.w)
	_draw_caption(caption, tl + Vector2(16, 0), false)
	_draw_caption(caption_right, tr - Vector2(16, 0), true)
	if noise_enabled:
		FilmGrain.draw(self, size, noise_seed, noise_opacity, noise_grain)


## A caption set into the top border at [param at] (its right end when [param right_aligned]).
func _draw_caption(text: String, at: Vector2, right_aligned: bool) -> void:
	if text == "":
		return
	var font := get_theme_default_font()
	var px := get_theme_default_font_size() - 3
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 12
	var x := at.x - w if right_aligned else at.x
	draw_rect(Rect2(x, at.y - px, w, px * 2), _color(&"background", Color(0.067, 0.082, 0.098)))
	var base := Vector2(x + 6, at.y + font.get_ascent(px) * 0.5 - 1)
	draw_string(
		font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, _color(&"caption", border_color)
	)


## The theme's [param name] colour for this type, else [param fallback].
func _color(name: StringName, fallback: Color) -> Color:
	if has_theme_color(name, &"OCMenuContainer"):
		return get_theme_color(name, &"OCMenuContainer")
	return fallback
