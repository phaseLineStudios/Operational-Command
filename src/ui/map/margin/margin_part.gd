class_name MarginPart
extends MapLayer
## One block of the sheet's bottom margin (legend, scales, diagrams ...), drawn in map px from
## the terrain the sheet shows, in the sheet's ink.

## Ink of the margin's text and lines.
const INK := Color(0.1, 0.09, 0.09)

## Body text size in px; [MapMargin] sets it from the map size.
var text_size: int = 14


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Size of headings.
func heading_size() -> int:
	return roundi(text_size * 1.3)


## Size of notes and captions.
func small_size() -> int:
	return roundi(text_size * 0.8)


# [param text] with its baseline at [param pos]; [param anchor] 0 = left, 0.5 = centre,
# 1 = right.
func _text(text: String, pos: Vector2, fs: int, anchor: float = 0.0, bold: bool = false) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := pos - Vector2(w * anchor, 0.0)
	for dx: float in [0.0, fs * 0.05] if bold else [0.0]:
		draw_string(font, at + Vector2(dx, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)


# [param text] wrapped to [param width] px from its first baseline at [param pos]; returns the
# baseline of the line after it.
func _paragraph(text: String, pos: Vector2, width: float, fs: int) -> float:
	var font := get_theme_default_font()
	draw_multiline_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, width, fs, -1, INK)
	return pos.y + font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, fs).y


# Baseline below a line of text of size [param fs] whose baseline is [param y].
func _next(y: float, fs: int) -> float:
	return y + fs * 1.3
