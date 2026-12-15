class_name MapBlip
extends Control
## A pulsing radar blip over its parent [TextureRect]'s picture (kept-aspect, centred), at a
## point given in the picture's pixels.

## Where the blip is, in the picture's pixels.
@export var at_px := Vector2.ZERO
@export var color := Color(1.0, 0.16, 0.12)
## Seconds per ping.
@export var period := 2.4
## Widest ring, in screen pixels.
@export var ring_radius := 46.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var p := point_in(get_parent() as TextureRect, at_px)
	if not p.is_finite():
		return
	var t := fmod(Time.get_ticks_msec() / 1000.0, period) / period
	var ring := color
	ring.a = 1.0 - t
	draw_arc(p, ring_radius * t, 0.0, TAU, 48, ring, 1.5, true)
	draw_circle(p, 9.0, Color(color, 0.18))
	draw_circle(p, 3.5 + sin(t * TAU) * 0.8, color)


## Where picture pixel [param px] of [param rect] (kept aspect, centred) is drawn, in its local
## space; INF without a picture.
static func point_in(rect: TextureRect, px: Vector2) -> Vector2:
	if rect == null or rect.texture == null:
		return Vector2.INF
	var tex := rect.texture.get_size()
	var fit := Vector2(rect.size.x / tex.x, rect.size.y / tex.y)
	var covered := rect.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var scale := maxf(fit.x, fit.y) if covered else minf(fit.x, fit.y)
	return (rect.size - tex * scale) * 0.5 + px * scale
