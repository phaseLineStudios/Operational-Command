class_name TheatreBoard
extends Control
## The main menu's big board, AFCENT's situation display: a radar sweep from AFCENT HQ over its
## parent [TextureRect]'s Central Europe map, with the formations of [TheatreFormations] as NATO
## symbols moving between garrison and training area. A symbol lights up as the sweep passes;
## hovering one shows its route and a card with its details.

## The map picture's Web Mercator window: px = lon * SCALE + OFFSET.x, py = OFFSET.y - y * SCALE
## (y = Mercator degrees); made with the picture (main_menu_map_crt.png).
const SCALE := 40.0
const OFFSET := Vector2(800.8001, 2843.6)
## The sweep's centre: AFCENT HQ, Brunssum (lon, lat).
const CENTRE := Vector2(5.97, 50.95)
## Symbol size on the board, in screen pixels.
const SYMBOL_PX := 34.0
## Cities marked on the board (name, lon / lat); formation labels keep clear of them.
const CITIES := {
	"BERLIN": Vector2(13.40, 52.52),
	"BONN": Vector2(7.10, 50.73),
	"BRUSSELS": Vector2(4.35, 50.85),
	"BUDAPEST": Vector2(19.04, 47.50),
	"COPENHAGEN": Vector2(12.57, 55.68),
	"HAMBURG": Vector2(10.00, 53.55),
	"LONDON": Vector2(-0.13, 51.51),
	"PARIS": Vector2(2.35, 48.86),
	"PRAGUE": Vector2(14.42, 50.09),
	"VIENNA": Vector2(16.37, 48.21),
	"WARSAW": Vector2(21.01, 52.23),
}
## How near the mouse must come to a symbol to hover it, in screen pixels.
const HOVER_PX := 18.0

## Seconds per turn of the sweep.
@export var sweep_period := 6.0
@export var friendly_color := Color(0.8, 0.92, 1.0)
## Lighter than the map's red, so hostile labels stand out on Warsaw Pact ground.
@export var hostile_color := Color(1.0, 0.45, 0.38)
@export var backing_color := Color(0.011, 0.014, 0.02, 0.85)

var _font: Font
var _symbols: Array[Texture2D] = []
## The formation under the mouse, or -1.
var _hover := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = get_theme_font(&"font", &"Label")
	for f in TheatreFormations.all():
		var s := MilSymbol.new()
		var east: bool = f["east"]
		s.affiliation = MilSymbol.Affiliation.ENEMY if east else MilSymbol.Affiliation.FRIEND
		s.kind = f["kind"]
		s.size = f["size"]
		_symbols.append(s.texture(96))


func _process(_delta: float) -> void:
	# only over open map: not through the menu or the panels drawn over it
	var over_map := get_viewport().gui_get_hovered_control() == get_parent()
	var t := Time.get_ticks_msec() / 1000.0
	_hover = _formation_at(get_local_mouse_position(), t) if over_map else -1
	queue_redraw()


## Picture pixel of [param lonlat] (degrees) on the board's map.
static func project(lonlat: Vector2) -> Vector2:
	var y := rad_to_deg(log(tan(PI / 4.0 + deg_to_rad(lonlat.y) / 2.0)))
	return Vector2(lonlat.x * SCALE + OFFSET.x, OFFSET.y - y * SCALE)


## Where [param formation] is (lon, lat) at [param t] seconds: there and back along its path,
## easing at the ends.
static func position_at(formation: Dictionary, t: float) -> Vector2:
	var path: Array = formation["path"]
	if path.size() == 1:  # stays at its garrison
		var home: Vector2 = path[0]
		return home
	var f := 0.5 - 0.5 * cos(_phase(formation, t) * TAU)  # 0 -> 1 -> 0
	var legs := path.size() - 1
	var at := f * legs
	var i := mini(int(at), legs - 1)
	var a: Vector2 = path[i]
	var b: Vector2 = path[i + 1]
	return a.lerp(b, at - i)


## What [param formation] is doing at [param t]: its activity and where it is heading.
static func activity_text(formation: Dictionary, t: float) -> String:
	var places: Array = formation["places"]
	if places.size() == 1:
		return "%s, %s" % [formation["activity"], places[0]]
	if _phase(formation, t) < 0.5:
		return "%s, MOVING TO %s" % [formation["activity"], places[-1]]
	return "RETURNING TO %s" % places[0]


## A grid reference for [param lonlat] that ticks over as a formation moves.
static func grid_text(lonlat: Vector2) -> String:
	return "32U %03d %03d" % [int(lonlat.x * 1000.0) % 1000, int(lonlat.y * 1000.0) % 1000]


static func _phase(formation: Dictionary, t: float) -> float:
	var period: float = formation["period"]
	return fmod(t, period) / period


func _formation_at(mouse: Vector2, t: float) -> int:
	var map := get_parent() as TextureRect
	if map == null or not Rect2(Vector2.ZERO, size).has_point(mouse):
		return -1
	var best := -1
	var best_d := HOVER_PX
	for i in TheatreFormations.all().size():
		var p := MapBlip.point_in(map, project(position_at(TheatreFormations.all()[i], t)))
		var d := p.distance_to(mouse)
		if d < best_d:
			best = i
			best_d = d
	return best


func _draw() -> void:
	var map := get_parent() as TextureRect
	if map == null or map.texture == null:
		return
	var centre := MapBlip.point_in(map, project(CENTRE))
	var reach := map.size.length()
	var now := Time.get_ticks_msec() / 1000.0
	var sweep := fmod(now / sweep_period, 1.0) * TAU
	_draw_sweep(centre, reach, sweep)
	var formations := TheatreFormations.all()
	if _hover >= 0:
		_draw_route(map, formations[_hover])
	var points: Array[Vector2] = []
	var taken: Array[Rect2] = []  # every symbol, then each label as it is placed
	for f in formations:
		var p := MapBlip.point_in(map, project(position_at(f, now)))
		points.append(p)
		taken.append(Rect2(p - Vector2.ONE * SYMBOL_PX * 0.5, Vector2.ONE * SYMBOL_PX))
	_draw_cities(map, taken)
	for i in formations.size():
		var p := points[i]
		var angle := fposmod((p - centre).angle(), TAU)
		var since := fposmod(sweep - angle, TAU) / TAU  # 0: just swept
		var glow := 1.0 if i == _hover else 0.55 + 0.45 * exp(-since * 4.0)
		_draw_formation(p, i, glow, taken)
	if _hover >= 0:
		var f := formations[_hover]
		var lonlat := position_at(f, now)
		_draw_card(MapBlip.point_in(map, project(lonlat)), f, lonlat, now)


## Draws the city marks, each name on the first free side of its mark; adds them to
## [param taken].
func _draw_cities(map: TextureRect, taken: Array[Rect2]) -> void:
	if _font == null:
		return
	var col := Color(friendly_color, 0.75)
	for city: String in CITIES:
		var lonlat: Vector2 = CITIES[city]
		var p := MapBlip.point_in(map, project(lonlat))
		var w := _font.get_string_size(city, 0, -1, 11).x + 6
		# next to the mark, or clear of a garrison's symbol on top of it
		var box := _free_box(p, Vector2(w, 16), [6.0, SYMBOL_PX * 0.5 + 2.0], taken, Rect2())
		draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), col)
		draw_string(_font, box.position + Vector2(3, 12), city, 0, -1, 11, col)


func _draw_sweep(centre: Vector2, reach: float, sweep: float) -> void:
	# a wedge behind the beam, fading as it trails: one fan, brightest at the beam
	var steps := 24
	var pts := PackedVector2Array([centre])
	var cols := PackedColorArray([Color(friendly_color, 0.0)])
	for i in steps + 1:
		pts.append(centre + Vector2.from_angle(sweep - i * 0.5 / steps) * reach)
		cols.append(Color(friendly_color, 0.2 * (1.0 - float(i) / steps)))
	draw_polygon(pts, cols)
	draw_line(centre, centre + Vector2.from_angle(sweep) * reach, Color(friendly_color, 0.5), 1.5)
	for r: float in [0.2, 0.4, 0.6, 0.8]:
		draw_arc(centre, reach * r, 0.0, TAU, 128, Color(friendly_color, 0.06), 1.0, true)
	draw_circle(centre, 3.0, friendly_color)
	draw_arc(centre, 7.0, 0.0, TAU, 24, friendly_color, 1.0, true)
	if _font != null:
		var col := Color(friendly_color, 0.7)
		draw_string(
			_font, centre + Vector2(11, 4), "AFCENT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col
		)


## Draws one formation; its label takes the first side of the symbol (right, left, below,
## above) that overlaps nothing in [param taken], which then gets the label.
func _draw_formation(p: Vector2, i: int, glow: float, taken: Array[Rect2]) -> void:
	var f := TheatreFormations.all()[i]
	var east: bool = f["east"]
	var col := Color(hostile_color if east else friendly_color, glow)
	var label := str(f["short"])
	var half := SYMBOL_PX * 0.5
	var symbol := Rect2(p - Vector2(half, half), Vector2.ONE * SYMBOL_PX)
	var w := 0.0 if _font == null else _font.get_string_size(label, 0, -1, 12).x + 8
	var box := _free_box(p, Vector2(w, 18), [half], taken, symbol)
	draw_rect(symbol, backing_color)  # dark plates, so symbols read over the red bloc
	draw_rect(box, backing_color)
	draw_texture_rect(_symbols[i], symbol, false, Color(1, 1, 1, glow))
	if i == _hover:
		draw_arc(p, half + 4.0, 0.0, TAU, 32, col, 1.5, true)
	if _font != null:
		draw_string(
			_font, box.position + Vector2(4, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col
		)


## The first box of [param box_size] beside [param p] (right, left, below, above; at each gap in
## [param gaps]) that overlaps nothing in [param taken] but [param own]; the first one tried
## when all overlap. Adds it to [param taken].
static func _free_box(
	p: Vector2, box_size: Vector2, gaps: Array[float], taken: Array[Rect2], own: Rect2
) -> Rect2:
	var first := Rect2()
	for gap in gaps:
		var sides: Array[Rect2] = [
			Rect2(p + Vector2(gap, -box_size.y * 0.5), box_size),
			Rect2(p + Vector2(-gap - box_size.x, -box_size.y * 0.5), box_size),
			Rect2(p + Vector2(-box_size.x * 0.5, gap), box_size),
			Rect2(p + Vector2(-box_size.x * 0.5, -gap - box_size.y), box_size),
		]
		if first == Rect2():
			first = sides[0]
		for side in sides:
			if not taken.any(func(r: Rect2) -> bool: return r != own and r.intersects(side)):
				taken.append(side)
				return side
	taken.append(first)
	return first


func _draw_route(map: TextureRect, f: Dictionary) -> void:
	var east: bool = f["east"]
	var col := Color(hostile_color if east else friendly_color, 0.8)
	var places: Array = f["places"]
	var prev := Vector2.INF
	var i := 0
	for lonlat: Vector2 in f["path"]:
		var p := MapBlip.point_in(map, project(lonlat))
		if prev.is_finite():
			draw_dashed_line(prev, p, col, 1.5, 6.0)
		prev = p
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), col)
		if _font != null:
			var at := p + Vector2(-20, 30 if i == 0 else -22)
			draw_string(_font, at, str(places[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
		i += 1


func _draw_card(p: Vector2, f: Dictionary, lonlat: Vector2, t: float) -> void:
	if _font == null:
		return
	var east: bool = f["east"]
	var col := hostile_color if east else friendly_color
	var lines: Array[String] = [
		str(f["name"]),
		"%s  //  %s" % [f["nation"], f["parent"]],
		"HQ        %s" % f["hq"],
		"FORCES    %s" % f["units"],
		"STATUS    %s" % activity_text(f, t),
		"POSITION  %s" % grid_text(lonlat),
	]
	var w := 0.0
	for line in lines:
		w = maxf(w, _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	var card := Rect2(p + Vector2(28, 14), Vector2(w + 24, lines.size() * 18 + 16))
	if card.end.x > size.x - 8:
		card.position.x = p.x - 28 - card.size.x
	card.position.y = clampf(card.position.y, 8.0, maxf(size.y - card.size.y - 8.0, 8.0))
	draw_rect(card, Color(backing_color, 0.95))
	draw_rect(card, col, false, 1.0)
	for i in lines.size():
		var c := col if i == 0 else Color(friendly_color, 0.85 if i < 2 else 0.7)
		var at := card.position + Vector2(12, 22 + i * 18)
		draw_string(_font, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
