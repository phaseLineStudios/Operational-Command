class_name MilSymbol
extends RefCounted
## NATO-style ground unit symbols (APP-6 / MIL-STD-2525 look) as textures.
##
## A symbol is a frame (shape by affiliation, dashed when planned), an icon (by
## unit kind), an echelon mark above the frame (by unit size), optional
## modifiers in the top and bottom of the frame, a headquarters staff, and a
## reinforced / reduced mark. Set the fields, then call [method texture]. It is
## built as SVG on a 200 x 200 canvas and rasterised synchronously, so it works
## headless and needs no viewport. Textures are cached.

## Affiliation; sets the frame shape and colour.
enum Affiliation { FRIEND, ENEMY, NEUTRAL, UNKNOWN }

## FILLED: coloured frame with black icon (cards, lists). OUTLINE: white lines on
## transparent, for tinting with modulate (counters on the map).
enum Style { FILLED, OUTLINE }

## PRESENT: solid frame. PLANNED (anticipated, not yet there): dashed frame.
enum Status { PRESENT, PLANNED }

## Strength compared with the unit's establishment, shown as (+), (-) or (±).
enum Strength { NORMAL, REINFORCED, REDUCED, REINFORCED_AND_REDUCED }

## Canvas size the geometry is defined on.
const CANVAS := 200.0
const STROKE := 4.0
const ICON_STROKE := 3.0
## Dash pattern of a planned unit's frame.
const PLANNED_DASH := "14 9"

const _FILL := {
	Affiliation.FRIEND: Color(0.5, 0.8, 1.0),
	Affiliation.ENEMY: Color(1.0, 0.5, 0.5),
	Affiliation.NEUTRAL: Color(0.5, 1.0, 0.5),
	Affiliation.UNKNOWN: Color(1.0, 1.0, 0.5),
}
const _FRAME := {
	Affiliation.FRIEND: Color(0.0, 0.6, 1.0),
	Affiliation.ENEMY: Color(1.0, 0.0, 0.0),
	Affiliation.NEUTRAL: Color(0.0, 0.8, 0.0),
	Affiliation.UNKNOWN: Color(1.0, 1.0, 0.0),
}
## Frame bounds on the canvas, used to place the echelon mark.
const _BOUNDS := {
	Affiliation.FRIEND: Rect2(25, 50, 150, 100),
	Affiliation.ENEMY: Rect2(28, 28, 144, 144),
	Affiliation.NEUTRAL: Rect2(45, 45, 110, 110),
	Affiliation.UNKNOWN: Rect2(30, 30, 140, 140),
}

## Icon shapes per unit kind on the canvas. Icons touching the frame differ per
## affiliation; [constant _ANY] is the shape for affiliations without their own entry.
## Shapes: ["l", x1, y1, x2, y2, ...] polyline, ["r", x, y, w, h, corner] rectangle,
## ["c", cx, cy, r, filled] circle.
const _F := Affiliation.FRIEND
const _E := Affiliation.ENEMY
const _N := Affiliation.NEUTRAL
## Key for the shape used by affiliations without their own entry.
const _ANY := -1

const _CROSS := {
	_F: [["l", 25, 50, 175, 150], ["l", 25, 150, 175, 50]],
	_E: [["l", 64, 64, 136, 136], ["l", 64, 136, 136, 64]],
	_ANY: [["l", 45, 45, 155, 155], ["l", 45, 155, 155, 45]],
}
const _TRACKS := ["r", 60, 79, 82, 44, 19.5]

const _ICONS := {
	UnitData.Kind.INFANTRY: _CROSS,
	UnitData.Kind.MOTORIZED:
	{
		_F: [["l", 25, 50, 175, 150], ["l", 25, 150, 175, 50], ["l", 100, 50, 100, 150]],
		_E: [["l", 64, 64, 136, 136], ["l", 64, 136, 136, 64], ["l", 100, 28, 100, 172]],
		_ANY: [["l", 45, 45, 155, 155], ["l", 45, 155, 155, 45], ["l", 100, 45, 100, 155]],
	},
	UnitData.Kind.MECHANIZED:
	{
		_F: [_TRACKS, ["l", 25, 50, 175, 150], ["l", 25, 150, 175, 50]],
		_E: [_TRACKS, ["l", 64, 64, 136, 136], ["l", 64, 136, 136, 64]],
		_ANY: [_TRACKS, ["l", 45, 45, 155, 155], ["l", 155, 45, 45, 155]],
	},
	UnitData.Kind.ARMOR: {_ANY: [_TRACKS]},
	UnitData.Kind.ANTI_TANK:
	{
		_F: [["l", 25, 150, 100, 52, 175, 150]],
		_E: [["l", 60, 132, 100, 30, 140, 132]],
		_N: [["l", 45, 150, 100, 47, 155, 150]],
		_ANY: [["l", 55, 135, 100, 33, 145, 135]],
	},
	UnitData.Kind.ANTI_AIR:
	{_ANY: [["l", 100, 80, 100, 120], ["l", 92, 90, 92, 110], ["l", 108, 90, 108, 110]]},
	UnitData.Kind.ARTILLERY: {_ANY: [["c", 100, 100, 15, true]]},
	UnitData.Kind.MORTAR:
	{_ANY: [["c", 100, 115, 5, false], ["l", 100, 110, 100, 80], ["l", 91, 90, 100, 80, 109, 90]]},
	UnitData.Kind.RECON:
	{
		_F: [["l", 25, 150, 175, 50]],
		_E: [["l", 64, 136, 136, 64]],
		_N: [["l", 45, 155, 155, 45]],
		_ANY: [["l", 50, 135, 150, 65]],
	},
	UnitData.Kind.ENGINEER:
	{_ANY: [["l", 60, 118, 60, 83, 140, 83, 140, 118], ["l", 100, 83, 100, 110]]},
	UnitData.Kind.MEDICAL:
	{
		_F: [["l", 25, 100, 175, 100], ["l", 100, 50, 100, 150]],
		_E: [["l", 28, 100, 172, 100], ["l", 100, 28, 100, 172]],
		_ANY: [["l", 45, 100, 155, 100], ["l", 100, 45, 100, 155]],
	},
	UnitData.Kind.SUPPLY:
	{
		_F: [["l", 25, 120, 175, 120]],
		_E: [["l", 50, 120, 150, 120]],
		_N: [["l", 45, 120, 155, 120]],
		_ANY: [["l", 35, 120, 165, 120]],
	},
	UnitData.Kind.HQ:
	{
		_F: [["l", 25, 80, 175, 80]],
		_E: [["l", 50, 80, 150, 80]],
		_N: [["l", 45, 80, 155, 80]],
		_ANY: [["l", 35, 80, 165, 80]],
	},
}

## Lower-left point of each frame, where a headquarters staff hangs.
const _STAFF_ANCHOR := {
	Affiliation.FRIEND: Vector2(25, 150),
	Affiliation.ENEMY: Vector2(28, 100),
	Affiliation.NEUTRAL: Vector2(45, 155),
	Affiliation.UNKNOWN: Vector2(30, 100),
}

static var _cache: Dictionary[String, ImageTexture] = {}

var affiliation := Affiliation.FRIEND
var kind := UnitData.Kind.INFANTRY
var size := UnitData.Size.PLATOON
var modifier_1 := UnitData.Modifier1.NONE
var modifier_2 := UnitData.Modifier2.NONE
var status := Status.PRESENT
var strength := Strength.NORMAL
var style := Style.FILLED


## The symbol of [param unit] (kind, size and modifiers) as seen by [param side]'s player.
static func for_unit(unit: UnitData, side: Stance.Side, p_style: Style = Style.FILLED) -> MilSymbol:
	var s := MilSymbol.new()
	s.affiliation = Affiliation.FRIEND if side == Stance.Side.FRIEND else Affiliation.ENEMY
	s.kind = unit.kind
	s.size = unit.size
	s.modifier_1 = unit.modifier_1
	s.modifier_2 = unit.modifier_2
	s.style = p_style
	return s


## The symbol as a texture [param pixels] wide and high; null if it cannot be drawn.
func texture(pixels: int = 128) -> ImageTexture:
	var key := (
		"%d:%d:%d:%d:%d:%d:%d:%d:%d"
		% [affiliation, kind, size, modifier_1, modifier_2, status, strength, style, pixels]
	)
	if not _cache.has(key):
		var img := Image.new()
		var err := img.load_svg_from_string(svg(), pixels / CANVAS)
		if err != OK:
			push_error("MilSymbol: SVG rasterisation failed (%s)" % error_string(err))
			return null
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## The symbol as an SVG document.
func svg() -> String:
	var outline := style == Style.OUTLINE
	var frame_color: Color = Color.WHITE if outline else _FRAME[affiliation]
	var ink := _hex(Color.WHITE if outline else Color.BLACK)
	var fill_color: Color = _FILL[affiliation]
	var fill := "none" if outline else _hex(fill_color)
	var bounds: Rect2 = _BOUNDS[affiliation]
	var parts: PackedStringArray = [
		'<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200" viewBox="0 0 200 200">',
		_frame(affiliation, fill, _hex(frame_color), status == Status.PLANNED),
		'<g fill="none" stroke="%s" stroke-width="%s">' % [ink, ICON_STROKE],
	]
	parts.append_array(_icon(kind, affiliation, ink))
	parts.append("</g>")
	parts.append_array(MilSymbolMarks.top(modifier_1, bounds, ink))
	parts.append_array(MilSymbolMarks.bottom(modifier_2, bounds, ink))
	if modifier_1 == UnitData.Modifier1.HQ:
		var anchor: Vector2 = _STAFF_ANCHOR[affiliation]
		parts.append(MilSymbolMarks.staff(anchor, ink))
	parts.append_array(_echelon(size, bounds, ink))
	parts.append_array(MilSymbolMarks.strength(strength, bounds, ink))
	parts.append("</svg>")
	return "".join(parts)


static func _frame(a: Affiliation, fill: String, stroke: String, dashed: bool) -> String:
	var style := 'fill="%s" stroke="%s" stroke-width="%s"' % [fill, stroke, STROKE]
	if dashed:
		style += ' stroke-dasharray="%s"' % PLANNED_DASH
	match a:
		Affiliation.FRIEND:
			return '<rect x="25" y="50" width="150" height="100" %s/>' % style
		Affiliation.ENEMY:
			return '<polygon points="100,28 172,100 100,172 28,100" %s/>' % style
		Affiliation.NEUTRAL:
			return '<rect x="45" y="45" width="110" height="110" %s/>' % style
	return '<circle cx="100" cy="100" r="70" %s/>' % style


## Echelon mark centred above the frame: dots (team to platoon), bars (company to
## regiment) or crosses (brigade and up).
static func _echelon(echelon: UnitData.Size, bounds: Rect2, ink: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cx := bounds.get_center().x
	var y := bounds.position.y - 16.0
	var marks: int
	var shape: String
	match echelon:
		UnitData.Size.TEAM:
			out.append(
				(
					'<circle cx="%s" cy="%s" r="7" fill="none" stroke="%s" stroke-width="3"/>'
					% [cx, y, ink]
				)
			)
			out.append(_line(Vector2(cx - 9, y + 9), Vector2(cx + 9, y - 9), ink, 3.0))
			return out
		UnitData.Size.SQUAD, UnitData.Size.SECTION, UnitData.Size.PLATOON:
			marks = echelon - UnitData.Size.TEAM
			shape = "dot"
		UnitData.Size.COMPANY, UnitData.Size.BATTALION, UnitData.Size.REGIMENT:
			marks = echelon - UnitData.Size.PLATOON
			shape = "bar"
		UnitData.Size.BRIGADE, UnitData.Size.DIVISION, UnitData.Size.CORPS, UnitData.Size.ARMY:
			marks = echelon - UnitData.Size.REGIMENT
			shape = "cross"
		_:
			return out
	var step := 18.0
	var x0 := cx - step * (marks - 1) * 0.5
	for i in marks:
		var x := x0 + step * i
		match shape:
			"dot":
				out.append('<circle cx="%s" cy="%s" r="6" fill="%s"/>' % [x, y, ink])
			"bar":
				out.append(_line(Vector2(x, y - 10), Vector2(x, y + 10), ink, 4.0))
			"cross":
				out.append(_line(Vector2(x - 7, y - 10), Vector2(x + 7, y + 10), ink, 3.5))
				out.append(_line(Vector2(x + 7, y - 10), Vector2(x - 7, y + 10), ink, 3.5))
	return out


static func _line(a: Vector2, b: Vector2, ink: String, width: float) -> String:
	return (
		'<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="%s" stroke-width="%s"/>'
		% [a.x, a.y, b.x, b.y, ink, width]
	)


static func _hex(c: Color) -> String:
	return "#" + c.to_html(false)


# SVG elements of the icon for [param k] in frame [param a]; empty for NONE.
static func _icon(k: UnitData.Kind, a: Affiliation, ink: String) -> PackedStringArray:
	var out := PackedStringArray()
	var variants: Dictionary = _ICONS.get(k, {})
	var shapes: Array = variants.get(a, variants.get(_ANY, []))
	for shape: Array in shapes:
		out.append(_element(shape, ink))
	return out


static func _element(shape: Array, ink: String) -> String:
	match shape[0]:
		"l":
			var pts := PackedStringArray()
			for i in range(1, shape.size(), 2):
				pts.append("%s,%s" % [shape[i], shape[i + 1]])
			return '<polyline points="%s"/>' % " ".join(pts)
		"r":
			return (
				'<rect x="%s" y="%s" width="%s" height="%s" rx="%s"/>'
				% [shape[1], shape[2], shape[3], shape[4], shape[5]]
			)
		"c":
			var fill := ink if shape[4] else "none"
			return (
				'<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % [shape[1], shape[2], shape[3], fill]
			)
	return ""
