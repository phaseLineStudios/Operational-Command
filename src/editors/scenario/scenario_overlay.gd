class_name ScenarioOverlay
extends RefCounted
## Draws what the author placed on the scenario map (units, player slots, task plans, triggers
## and their links) at a fixed screen size, and finds what is under the mouse.

## Glyph sizes in screen pixels.
const UNIT_PX := 40.0
const SLOT_PX := 32.0
const TASK_PX := 24.0
const TRIGGER_PX := 24.0
## Handle size of areas and minefields.
const HANDLE_PX := 16.0
## What a link can start from.
const LINKABLE: Array[ScenarioPick.Kind] = [
	ScenarioPick.Kind.UNIT, ScenarioPick.Kind.TASK, ScenarioPick.Kind.TRIGGER
]
## Colours of commander areas by [enum IntentArea.Kind].
const AREA_COLORS: Array[Color] = [
	Color(0.1, 0.4, 0.9), Color(0.85, 0.15, 0.1), Color(0.9, 0.6, 0.1)
]
const CHAIN_COLOR := Color(0.1, 0.1, 0.1, 0.8)
const LINK_COLOR := Color(0.85, 0.2, 0.9, 0.9)
const SELECT_COLOR := Color(1.0, 0.55, 0.0)
const TRIGGER_COLOR := Color(0.2, 0.5, 1.0)
const SLOT_ICON := preload("res://assets/textures/units/slot_icon.png")
const TRIGGER_ICON := preload("res://assets/textures/ui/editors_trigger.png")
const TASK_ICONS: Dictionary[String, Texture2D] = {
	"move": preload("res://assets/textures/ui/editors_task_move.png"),
	"defend": preload("res://assets/textures/ui/editors_task_defend.png"),
	"wait": preload("res://assets/textures/ui/editors_task_wait.png"),
	"patrol": preload("res://assets/textures/ui/editors_task_patrol.png"),
	"set_behaviour": preload("res://assets/textures/ui/editors_task_behaviour.png"),
	"set_combat_mode": preload("res://assets/textures/ui/editors_task_combatmode.png"),
}

var _symbols: Dictionary[String, Texture2D] = {}


## Icon of a task of [param type] (its file name, e.g. "move").
static func task_icon(type: String) -> Texture2D:
	return TASK_ICONS.get(type, TASK_ICONS["move"])


## Make the unit symbols again (a unit template changed).
func forget_symbols() -> void:
	_symbols.clear()


## Map symbol of placed unit [param u].
func unit_symbol(u: PlacedUnit) -> Texture2D:
	var key := "%s/%d" % [u.unit_id, u.side]
	if not _symbols.has(key):
		var template := Content.unit(u.unit_id)
		var tex: Texture2D = null
		if template:
			tex = MilSymbol.for_unit(template, u.side).texture(64)
		_symbols[key] = tex
	return _symbols[key]


## Draw [param data] on [param canvas] (terrain metres; [param mpp] metres per screen pixel).
## [param hover] and [param selected] are highlighted.
func draw(
	canvas: Control, data: ScenarioData, mpp: float, hover: ScenarioPick, selected: ScenarioPick
) -> void:
	var font := canvas.get_theme_default_font()
	for c in data.commanders:
		for a in c.areas:
			var col := AREA_COLORS[a.kind]
			var fill := col
			fill.a = 0.12
			canvas.draw_circle(a.center_m, a.radius_m, fill)
			canvas.draw_arc(a.center_m, a.radius_m, 0, TAU, 48, col, 2 * mpp)
			canvas.draw_circle(a.center_m, HANDLE_PX * 0.5 * mpp, col)
			var side := "Friend" if c.side == Stance.Side.FRIEND else "Enemy"
			_title(canvas, font, "%s: %s" % [side, a.name], a.center_m, HANDLE_PX, mpp)
	for m in data.minefields:
		var col := Color(0.8, 0.1, 0.1) if m.side == Stance.Side.ENEMY else Color(0.1, 0.3, 0.9)
		var fill := col
		fill.a = 0.15
		canvas.draw_circle(m.position_m, m.radius_m, fill)
		canvas.draw_arc(m.position_m, m.radius_m, 0, TAU, 32, col, 2 * mpp)
		var h := HANDLE_PX * 0.5 * mpp
		canvas.draw_line(m.position_m - Vector2(h, h), m.position_m + Vector2(h, h), col, 2 * mpp)
		canvas.draw_line(m.position_m - Vector2(h, -h), m.position_m + Vector2(h, -h), col, 2 * mpp)
	for i in data.triggers.size():
		var t := data.triggers[i]
		var color := TRIGGER_COLOR
		color.a = 0.15
		if t.shape == ScenarioTrigger.Shape.CIRCLE:
			canvas.draw_circle(t.center_m, t.size_m.x * 0.5, color)
			canvas.draw_arc(t.center_m, t.size_m.x * 0.5, 0, TAU, 48, TRIGGER_COLOR, 2 * mpp)
		else:
			var r := Rect2(t.center_m - t.size_m * 0.5, t.size_m)
			canvas.draw_rect(r, color)
			canvas.draw_rect(r, TRIGGER_COLOR, false, 2 * mpp)
		for ui in t.synced_units:
			if ui < data.units.size():
				_line(canvas, t.center_m, data.units[ui].position_m, LINK_COLOR, mpp, true)
		for si in t.synced_slots:
			if si < data.deployment.slots.size():
				var slot_at := data.deployment.slots[si].start_position_m
				_line(canvas, t.center_m, slot_at, LINK_COLOR, mpp, true)
		for ti in t.synced_tasks:
			if ti < data.tasks.size():
				_line(canvas, t.center_m, data.tasks[ti].position_m, LINK_COLOR, mpp, true)
	for ui in data.units.size():
		var from := data.units[ui].position_m
		for ti in ScenarioEdits.unit_chain(data, ui):
			var to := data.tasks[ti].position_m
			_line(canvas, from, to, CHAIN_COLOR, mpp, false)
			from = to
	for i in data.tasks.size():
		var t := data.tasks[i]
		_glyph(canvas, task_icon(t.type_name()), t.position_m, TASK_PX, mpp)
	for i in data.deployment.slots.size():
		var s := data.deployment.slots[i]
		_glyph(canvas, SLOT_ICON, s.start_position_m, SLOT_PX, mpp)
		_title(canvas, font, s.title, s.start_position_m, SLOT_PX, mpp)
	for i in data.units.size():
		var u := data.units[i]
		_glyph(canvas, unit_symbol(u), u.position_m, UNIT_PX, mpp)
		_title(canvas, font, u.callsign, u.position_m, UNIT_PX, mpp)
	for i in data.triggers.size():
		_glyph(canvas, TRIGGER_ICON, data.triggers[i].center_m, TRIGGER_PX, mpp)
	for pick: ScenarioPick in [hover, selected]:
		if pick:
			var at := ScenarioEdits.position_of(data, pick)
			var r := size_px(pick.kind) * 0.5 + 4
			canvas.draw_arc(at, r * mpp, 0, TAU, 32, SELECT_COLOR, 2 * mpp)


## Screen size of a glyph of [param kind].
static func size_px(kind: ScenarioPick.Kind) -> float:
	match kind:
		ScenarioPick.Kind.UNIT:
			return UNIT_PX
		ScenarioPick.Kind.SLOT:
			return SLOT_PX
		ScenarioPick.Kind.TASK:
			return TASK_PX
		ScenarioPick.Kind.TRIGGER:
			return TRIGGER_PX
		_:
			return HANDLE_PX


## The glyph under [param pos_m], top-most first (units, slots, triggers, tasks); null for none.
static func pick_at(data: ScenarioData, pos_m: Vector2, mpp: float) -> ScenarioPick:
	var kinds: Array[ScenarioPick.Kind] = [
		ScenarioPick.Kind.UNIT,
		ScenarioPick.Kind.SLOT,
		ScenarioPick.Kind.TRIGGER,
		ScenarioPick.Kind.TASK,
		ScenarioPick.Kind.AREA,
		ScenarioPick.Kind.MINEFIELD,
	]
	for kind in kinds:
		for i in range(ScenarioEdits.count(data, kind) - 1, -1, -1):
			var pick := ScenarioPick.new(kind, i)
			var reach := size_px(kind) * 0.5 * mpp
			if ScenarioEdits.position_of(data, pick).distance_to(pos_m) <= reach:
				return pick
	return null


static func _glyph(canvas: Control, tex: Texture2D, at: Vector2, px: float, mpp: float) -> void:
	if tex == null:
		canvas.draw_circle(at, px * 0.5 * mpp, Color.GRAY)
		return
	var size := Vector2(tex.get_width(), tex.get_height())
	size *= px * mpp / maxf(size.x, size.y)
	canvas.draw_texture_rect(tex, Rect2(at - size * 0.5, size), false)


static func _title(
	canvas: Control, font: Font, text: String, at: Vector2, px: float, mpp: float
) -> void:
	var size := 14
	var pos := at + Vector2(0, (px * 0.5 + 14) * mpp)
	canvas.draw_set_transform(pos, 0, Vector2.ONE * mpp)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	canvas.draw_string_outline(
		font, Vector2(-width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color.WHITE
	)
	canvas.draw_string(
		font, Vector2(-width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.BLACK
	)
	canvas.draw_set_transform(Vector2.ZERO)


static func _line(
	canvas: Control, a: Vector2, b: Vector2, color: Color, mpp: float, dashed: bool
) -> void:
	if dashed:
		canvas.draw_dashed_line(a, b, color, 2 * mpp, 8 * mpp)
	else:
		canvas.draw_line(a, b, color, 2 * mpp)
	var dir := (b - a).normalized()
	if dir == Vector2.ZERO:
		return
	var tip := b - dir * TASK_PX * 0.5 * mpp
	var side := dir.orthogonal() * 5 * mpp
	var back := tip - dir * 10 * mpp
	canvas.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), color)
