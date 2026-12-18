class_name TerrainSelectTool
extends TerrainTool
## Picks features to move, delete or change: click one (Shift adds or takes it away), drag a box
## round several, drag the selection to move it. With one picked, its properties (brush, width,
## label, rotation, scale, text) are in the options.

## Drawn round what is picked.
const PICKED_COLOR := Color(1.0, 0.55, 0.0)

## Features picked: points, lines, areas and labels of [member TerrainEditor.data].
var picked: Array[Resource] = []
var _box_from := Vector2.INF
var _move_from := Vector2.INF
var _move_before: Array[Resource] = []
var _seen_version := -1


func _init(p_editor: TerrainEditor) -> void:
	super(p_editor)
	title = "Select"
	icon = preload("res://assets/textures/ui/editors_select_tool.png")
	hints = PackedStringArray(
		[
			"LMB - Pick / drag to move",
			"Shift+LMB - Add / remove",
			"LMB drag on empty - Box",
			"Delete - Delete picked",
			"Esc - Drop"
		]
	)


func build_options(box: Container) -> void:
	_resolve()
	EditorShell.section(box, "Selection")
	var count := Label.new()
	count.text = "Nothing picked." if picked.is_empty() else "%d picked." % picked.size()
	box.add_child(count)
	if picked.size() == 1:
		TerrainSelectProperties.build(self, box, picked[0])
	if not picked.is_empty():
		var delete := Button.new()
		delete.text = "Delete"
		EditorIcons.decorate(delete)
		delete.pressed.connect(_delete)
		box.add_child(delete)


func info() -> String:
	return "Pick features to move, delete or change."


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	_resolve()
	mouse_m = pos_m
	var mb := event as InputEventMouseButton
	if event is InputEventMouseMotion:
		if _move_from.is_finite():
			_move_to(pos_m - _move_from)
		editor.view.redraw_overlay()
		return _move_from.is_finite() or _box_from.is_finite()
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return false
	if mb.pressed:
		var hit := hit_at(pos_m)
		if mb.shift_pressed:
			if hit in picked:
				picked.erase(hit)
			elif hit:
				picked.append(hit)
			else:
				_box_from = pos_m
		elif hit:
			if hit not in picked:
				picked = [hit]
			_move_from = pos_m
			_move_before.assign(picked.map(func(f: Resource) -> Resource: return copy_of(f)))
		else:
			picked.clear()
			_box_from = pos_m
	else:
		if _box_from.is_finite():
			_pick_box(Rect2(_box_from, Vector2.ZERO).expand(pos_m), mb.shift_pressed)
		_end_move()
		_box_from = Vector2.INF
	editor.rebuild_options()
	editor.view.redraw_overlay()
	return true


func key(event: InputEventKey) -> bool:
	_resolve()
	match event.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			if picked.is_empty():
				return false
			_delete()
		KEY_ESCAPE:
			picked.clear()
			editor.rebuild_options()
		_:
			return false
	editor.view.redraw_overlay()
	return true


func draw(canvas: Control) -> void:
	_resolve()
	var width := 2.0 * editor.view.metres_per_pixel()
	for f in picked:
		if f is TerrainPoint or f is TerrainLabel:
			var spot: Vector2 = f.get("pos")
			canvas.draw_arc(spot, _reach(f), 0, TAU, 24, PICKED_COLOR, width)
		else:
			var outline: PackedVector2Array = f.get("points")
			outline = outline.duplicate()
			if f is TerrainSurface and outline.size() > 2:
				outline.append(outline[0])
			if outline.size() >= 2:
				canvas.draw_polyline(outline, PICKED_COLOR, width * 1.5)
	if _box_from.is_finite() and mouse_m.is_finite():
		var box := Rect2(_box_from, Vector2.ZERO).expand(mouse_m)
		canvas.draw_rect(box, Color(PICKED_COLOR, 0.1))
		canvas.draw_rect(box, PICKED_COLOR, false, width)


func deactivate() -> void:
	_end_move()
	_box_from = Vector2.INF
	mouse_m = Vector2.INF


## The feature under [param pos_m], topmost first: labels, points, lines, then areas.
func hit_at(pos_m: Vector2) -> Resource:
	var data := editor.data
	for list: Array in [data.labels, data.points]:
		for i in range(list.size() - 1, -1, -1):
			var f: Resource = list[i]
			var spot: Vector2 = f.get("pos")
			if spot.distance_to(pos_m) <= _reach(f):
				return f
	for i in range(data.lines.size() - 1, -1, -1):
		var l := data.lines[i]
		var reach := pick_m() + l.width_px * 0.5
		for j in l.points.size() - 1:
			var near := Geometry2D.get_closest_point_to_segment(pos_m, l.points[j], l.points[j + 1])
			if near.distance_to(pos_m) <= reach:
				return l
	for i in range(data.surfaces.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(pos_m, data.surfaces[i].points):
			return data.surfaces[i]
	return null


## Record a change to the one picked feature: [param after] replaces it. Changes of the same
## [param what] in a row join into one undo step (typing a label).
func change_picked(what: String, after: Resource) -> void:
	# the id keeps edits of different features from merging into one step
	var action := "%s #%d" % [what, after.get("id")]
	editor.change_feature(action, editor.list_of(after), picked[0], after, false, true)
	picked[0] = after
	_seen_version = editor.doc.history.get_version()


# Points and labels: how far from their spot they are picked (as their own tools pick them).
func _reach(f: Resource) -> float:
	if f is TerrainLabel:
		return LabelTool.reach_of(f as TerrainLabel, pick_m())
	return PointTool.reach_of(f as TerrainPoint, editor.brushes, pick_m())


# Pick what lies wholly inside [param box] (added to the picked with [param adding]).
func _pick_box(box: Rect2, adding: bool) -> void:
	if not adding:
		picked.clear()
	var have := {}  # a set: thousands of buildings in a box
	for f in picked:
		have[f] = true
	var data := editor.data
	for list: Array in [data.surfaces, data.lines, data.points, data.labels]:
		for f: Resource in list:
			if have.has(f):
				continue
			if f is TerrainPoint or f is TerrainLabel:
				var spot: Vector2 = f.get("pos")
				if box.has_point(spot):
					picked.append(f)
				continue
			var inside := true
			for p: Vector2 in f.get("points"):
				if not box.has_point(p):
					inside = false
					break
			if inside:
				picked.append(f)


func _move_to(offset: Vector2) -> void:
	for i in picked.size():
		var f := picked[i]
		var was := _move_before[i]
		if f is TerrainPoint or f is TerrainLabel:
			var spot: Vector2 = was.get("pos")
			f.set("pos", editor.terrain_clamp(spot + offset))
		else:
			var moved := PackedVector2Array()
			for p: Vector2 in was.get("points"):
				moved.append(editor.terrain_clamp(p + offset))
			f.set("points", moved)
	for f in picked:
		editor.refresh_soon(_layer_of(f))


static func _layer_of(f: Resource) -> StringName:
	if f is TerrainPoint:
		return &"Points"
	if f is TerrainLine:
		return &"Lines"
	if f is TerrainLabel:
		return &"Labels"
	return &"Surfaces"


func _end_move() -> void:
	if _move_from.is_finite() and mouse_m.is_finite() and mouse_m != _move_from:
		# the picked (in the lists, moved) stay picked; the history keeps copies of its own
		var afters: Array = picked.map(func(f: Resource) -> Resource: return copy_of(f))
		editor.change_features("Move", _move_before.duplicate(), afters, true)
		_seen_version = editor.doc.history.get_version()
	_move_from = Vector2.INF
	_move_before.clear()


func _delete() -> void:
	var nulls: Array = []
	nulls.resize(picked.size())
	editor.change_features("Delete", picked.duplicate(), nulls)
	picked.clear()
	editor.rebuild_options()


# After undo or redo the lists hold other objects: pick those with the same ids, if still there.
func _resolve() -> void:
	var version := editor.doc.history.get_version()
	if version == _seen_version:
		return
	_seen_version = version
	if picked.is_empty():
		return
	var by_kind := {}  # by script: lists as keys compare by contents
	for f in picked:
		var kind: Script = f.get_script()
		if not by_kind.has(kind):
			var ids := {}
			for g: Resource in editor.list_of(f):
				ids[g.get("id")] = g
			by_kind[kind] = ids
	var now: Array[Resource] = []
	for f in picked:
		var ids: Dictionary = by_kind[f.get_script()]
		var same: Resource = ids.get(f.get("id"))
		if same:
			now.append(same)
	picked = now
	editor.rebuild_options()


## A copy of feature [param f] with its own points.
static func copy_of(f: Resource) -> Resource:
	var out := f.duplicate()
	if "points" in out:
		var points: PackedVector2Array = f.get("points")
		out.set("points", points.duplicate())
	return out
