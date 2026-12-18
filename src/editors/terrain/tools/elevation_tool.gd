class_name ElevationTool
extends TerrainTool
## Paints the heightmap: raise, lower or smooth under a round brush with a soft edge. One drag
## is one undo step.

enum Mode { RAISE, LOWER, SMOOTH }

var mode := Mode.RAISE
var radius_m := 100.0
## Share of the radius at full strength; the rest fades out.
var falloff := 0.5
## Metres per application.
var strength_m := 3.0
var _before: Image


func _init(p_editor: TerrainEditor) -> void:
	super(p_editor)
	title = "Elevation"
	icon = preload("res://assets/textures/ui/editors_elevation_tool.png")
	hints = PackedStringArray(["LMB - Paint"])


func build_options(box: Container) -> void:
	var modes := OptionButton.new()
	for m: String in Mode.keys():
		modes.add_icon_item(EditorIcons.for_text(m.capitalize()), m.capitalize())
	modes.selected = mode
	modes.item_selected.connect(func(i: int) -> void: mode = i as Mode)
	box.add_child(modes)
	slider(box, "Radius (m)", 5, 500, 1, radius_m, func(v: float) -> void: radius_m = v)
	slider(box, "Falloff", 0, 1, 0.01, falloff, func(v: float) -> void: falloff = v)
	slider(box, "Strength (m)", 0.1, 10, 0.1, strength_m, func(v: float) -> void: strength_m = v)


func info() -> String:
	return "Edit terrain elevation."


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	mouse_m = pos_m
	editor.view.redraw_overlay()
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_before = editor.data.elevation.duplicate()
			paint(editor.data, pos_m)
			editor.refresh_soon()
		elif _before:
			var after := editor.data.elevation.duplicate()
			var img := editor.data.elevation
			editor.doc.act(
				"Elevation stroke", img.copy_from.bind(after), img.copy_from.bind(_before), true
			)
			_before = null
		return true
	if event is InputEventMouseMotion and _before:
		paint(editor.data, pos_m)
		editor.refresh_soon(&"Contours")
		return true
	return false


## Apply the brush once to [param data]'s heightmap at [param pos_m].
func paint(data: TerrainData, pos_m: Vector2) -> void:
	var img := data.elevation
	var res := maxf(data.elevation_resolution_m, 1.0)
	var c := pos_m / res
	var r := radius_m / res
	var hard := r * clampf(falloff, 0.0, 1.0)
	var source: Image = img.duplicate() if mode == Mode.SMOOTH else img
	for y in range(floori(c.y - r), ceili(c.y + r) + 1):
		for x in range(floori(c.x - r), ceili(c.x + r) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var d := Vector2(x, y).distance_to(c)
			if d > r:
				continue
			var w := (
				1.0
				if d <= hard
				else 1.0 - smoothstep(0.0, 1.0, (d - hard) / maxf(r - hard, 0.0001))
			)
			var h := img.get_pixel(x, y).r
			match mode:
				Mode.RAISE:
					h += strength_m * w
				Mode.LOWER:
					h -= strength_m * w
				Mode.SMOOTH:
					h = lerpf(h, _average(source, x, y), w * 0.5)
			img.set_pixel(x, y, Color(h, 0, 0))


func draw(canvas: Control) -> void:
	if not mouse_m.is_finite():
		return
	var width := 2.0 * editor.view.metres_per_pixel()
	canvas.draw_arc(mouse_m, radius_m, 0, TAU, 64, Color(0.2, 0.6, 1.0, 0.8), width)
	if falloff > 0.0:
		canvas.draw_arc(mouse_m, radius_m * falloff, 0, TAU, 64, Color(0.2, 0.6, 1.0, 0.4), width)


func deactivate() -> void:
	mouse_m = Vector2.INF
	_before = null


static func _average(img: Image, x: int, y: int) -> float:
	var sum := 0.0
	var n := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var px := Vector2i(x + dx, y + dy)
			if px.x >= 0 and px.y >= 0 and px.x < img.get_width() and px.y < img.get_height():
				sum += img.get_pixelv(px).r
				n += 1
	return sum / n
