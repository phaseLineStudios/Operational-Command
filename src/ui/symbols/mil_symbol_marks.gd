class_name MilSymbolMarks
extends RefCounted
## The extra marks of a [MilSymbol] as SVG elements: frame modifiers (top and
## bottom of the frame), the headquarters staff, and the reinforced / reduced
## mark. Godot's SVG rasteriser has no text, so letters use a small stroke font.

## Stroke width of every mark.
const STROKE := 3.0
## Distance between letter origins; letters are 10 x 14.
const LETTER_ADVANCE := 13.0
## Length of the headquarters staff below the frame.
const STAFF_LENGTH := 44.0

# Stroke font: SVG path data for each letter in a 10 x 14 box.
const _LETTERS := {
	"E": "M10 0H0V14H10M0 7H8",
	"O": "M5 0C-1.7 0 -1.7 14 5 14C11.7 14 11.7 0 5 0Z",
	"D": "M0 0V14H4C11 14 11 0 4 0Z",
	"M": "M0 14V0L5 8L10 0V14",
	"(": "M7 0C2 4 2 10 7 14",
	")": "M3 0C8 4 8 10 3 14",
	"+": "M5 3V11M1 7H9",
	"-": "M1 7H9",
	"±": "M5 1V9M1 5H9M1 12H9",
}


## Elements for [param m], centred in the top band of a frame with [param bounds].
static func top(m: UnitData.Modifier1, bounds: Rect2, ink: String) -> PackedStringArray:
	var c := Vector2(bounds.get_center().x, bounds.position.y + bounds.size.y * 0.2)
	match m:
		UnitData.Modifier1.BRIDGE:
			return [
				_path("M%s %s l5 4 h22 l5 -4" % [c.x - 16, c.y - 6], ink),
				_path("M%s %s l5 -4 h22 l5 4" % [c.x - 16, c.y + 8], ink),
			]
		UnitData.Modifier1.EOD:
			return word("EOD", c, ink)
	return []


## Elements for [param m], centred in the bottom band of a frame with [param bounds].
static func bottom(m: UnitData.Modifier2, bounds: Rect2, ink: String) -> PackedStringArray:
	var c := Vector2(bounds.get_center().x, bounds.end.y - bounds.size.y * 0.2)
	var at := "M%s %s " % [c.x - 20, c.y]
	match m:
		UnitData.Modifier2.SUPPLY:
			return [_path(at + "h40", ink)]
		UnitData.Modifier2.AIR_DEFENCE:
			return [_path("M%s %s q20 -24 40 0" % [c.x - 20, c.y + 6], ink)]
		UnitData.Modifier2.DEMOLITION:
			return word("DEM", c, ink)
		UnitData.Modifier2.AIRBORNE:
			return [_path("M%s %s q10 -12 20 0 q10 -12 20 0" % [c.x - 20, c.y + 4], ink)]
		UnitData.Modifier2.AMPHIBIOUS:
			return [_path(at + "q5 -7 10 0 t10 0 t10 0 t10 0", ink)]
		UnitData.Modifier2.RIVERINE:
			return [_path("M%s %s l6 9 h24 l6 -9" % [c.x - 18, c.y - 4], ink)]
		UnitData.Modifier2.TRACKED:
			return [
				(
					'<rect x="%s" y="%s" width="36" height="12" rx="6" fill="none" stroke="%s" stroke-width="%s"/>'
					% [c.x - 18, c.y - 6, ink, STROKE]
				)
			]
	return []


## The headquarters staff: a line down from [param anchor], the frame's lower left.
static func staff(anchor: Vector2, ink: String) -> String:
	return _path("M%s %s v%s" % [anchor.x, anchor.y, STAFF_LENGTH], ink)


## "(+)", "(-)" or "(±)" above the frame's right end; nothing for NORMAL.
static func strength(s: MilSymbol.Strength, bounds: Rect2, ink: String) -> PackedStringArray:
	var sign := ""
	match s:
		MilSymbol.Strength.REINFORCED:
			sign = "+"
		MilSymbol.Strength.REDUCED:
			sign = "-"
		MilSymbol.Strength.REINFORCED_AND_REDUCED:
			sign = "±"
	if sign == "":
		return []
	var text := "(%s)" % sign
	var half := _width(text) * 0.5
	return word(text, Vector2(bounds.end.x - half, bounds.position.y - 16.0), ink)


## [param text] in the stroke font, centred on [param centre]; unknown letters are skipped.
static func word(text: String, centre: Vector2, ink: String) -> PackedStringArray:
	var out := PackedStringArray()
	var x := centre.x - _width(text) * 0.5
	for ch in text:
		if _LETTERS.has(ch):
			var d: String = _LETTERS[ch]
			var at := 'transform="translate(%s %s)"' % [x, centre.y - 7.0]
			out.append(_path(d, ink, STROKE * 0.8).replace("<path ", "<path %s " % at))
		x += LETTER_ADVANCE
	return out


static func _width(text: String) -> float:
	return text.length() * LETTER_ADVANCE - (LETTER_ADVANCE - 10.0)


static func _path(d: String, ink: String, width: float = STROKE) -> String:
	return (
		'<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linejoin="round"/>'
		% [d, ink, width]
	)
