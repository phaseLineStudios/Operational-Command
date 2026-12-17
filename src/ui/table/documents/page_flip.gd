class_name PageFlip
extends MeshInstance3D
## A sheet that turns over a page's hinge (page_flip.gdshader): it curls up off the page to stand
## upright, then settles into a rest pose over the hinge. Shown over the page, it carries one
## page's picture over (or back down) while the page under it already shows another; at rest it
## is the pile of pages turned over a clipboard's clip, lying past the clip on the table or
## hanging down the back when the clipboard is held up.
##
## Its rest pose is a polyline in the sheet's (z, y) plane from the hinge, made by
## [member rest_shape] for the way gravity pulls ([method drape] for paper over a clip), smoothed
## and laid along the sheet; the sheet runs on straight past its end.
##
## Built from the page's own quad (flat, in the x-z plane): the hinge is its far edge (smallest
## z: a clipboard's clip) or its left edge (smallest x: a book's spine), an inset in from that
## edge, and it turns toward -z or -x.

## Which edge of the page the sheet turns on.
enum Hinge { FAR, LEFT }

## Sheet strips from hinge to free edge (page_flip.gdshader's rest arrays hold STRIPS + 1).
const STRIPS := 32
## Rounds of corner cutting that soften a rest pose's polyline.
const SMOOTHING := 3
## Paper falling to the table turns over this length (it does not crease).
const DRAPE_BEND_M := 0.035
## Steps a drape is traced in.
const DRAPE_STEP_M := 0.002
## A drape keeps this far off the board and lies this far above the table.
const DRAPE_CLEAR_M := 0.0015
const SHADER := preload("res://ui/table/documents/page_flip.gdshader")

## Seconds a turn takes.
@export var duration := 0.55

## A turn is playing.
var busy := false
## The rest pose for the way gravity pulls in the sheet's (z, y) plane: func(gravity: Vector2)
## -> PackedVector2Array (a polyline from the hinge).
var rest_shape: Callable
## Follow gravity as the page is turned about (else it pulls straight down the sheet's -y): it
## tells a clipboard lying flat from one held up.
var follow_gravity := false

var _material: ShaderMaterial
var _length := 0.0
var _gravity := Vector2.INF  # as the rest pose was last made for


## Lay the sheet over surface [param surface] of [param paper] (a flat quad), hinged on
## [param hinge] [param inset] in from that edge, looking like [param look] (a paper.gdshader
## material: its paper, page rect and flip).
func setup(
	paper: MeshInstance3D, surface: int, look: ShaderMaterial, hinge := Hinge.FAR, inset := 0.0
) -> void:
	var arrays := (paper.mesh as ArrayMesh).surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var lo := verts[0]
	var hi := verts[0]
	for v in verts:
		lo = lo.min(v)
		hi = hi.max(v)
	# The sheet's own frame: x along the hinge, z from the hinge to the free edge, y up.
	if hinge == Hinge.FAR:
		transform = Transform3D(Basis.IDENTITY, Vector3(0.0, lo.y, lo.z + inset))
	else:
		var spine := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		transform = Transform3D(spine, Vector3(lo.x + inset, lo.y, 0.0))
	var along := Vector2(lo.x, hi.x) if hinge == Hinge.FAR else Vector2(-hi.z, -lo.z)
	var length := ((hi.z - lo.z) if hinge == Hinge.FAR else (hi.x - lo.x)) - inset
	_length = length
	var corners := _corner_uvs(lo, hi, verts, uvs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in STRIPS + 1:
		var s := length * k / STRIPS
		for x: float in [along.x, along.y]:
			st.set_uv(_uv_at(transform * Vector3(x, 0.0, s), lo, hi, corners))
			st.set_uv2(_uv_at(transform * Vector3(x, 0.0, length - s), lo, hi, corners))
			st.add_vertex(Vector3(x, 0.0, s))
	for k in STRIPS:  # clockwise seen from above: the printed side faces up
		var i := k * 2
		st.add_index(i)
		st.add_index(i + 1)
		st.add_index(i + 2)
		st.add_index(i + 1)
		st.add_index(i + 3)
		st.add_index(i + 2)
	mesh = st.commit()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	for p: StringName in [&"paper_albedo", &"paper_normal", &"page_rect", &"paper_flip"]:
		_material.set_shader_parameter(p, look.get_shader_parameter(p))
	_material.set_shader_parameter(&"sheet_length", length)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = paper.layers  # lit like its page (a reading light's layer)
	visible = false
	paper.add_child(self)


## The rest pose for [param gravity] (in the sheet's (z, y) plane), one point per strip edge.
func rest_points(gravity: Vector2) -> PackedVector2Array:
	return _along(rest_shape.call(gravity) as PackedVector2Array)


## Paper turned over a clip: it rides [param over] (the clip's outline from the hinge, clear of
## it) and leaves its back end along its slope, then bends without creasing. Lying flat
## ([param gravity] (z, y) straight down) it falls past the board's top edge (z [param edge])
## onto the table (the board's underside, y [param under]) and runs on along it; held up, the
## reader keeps the turned pages out of the way against the board's back: one even bend from the
## clip round the top to the back, then flat along it. [param length] is the sheet's.
static func drape(
	over: PackedVector2Array, gravity: Vector2, edge: float, under: float, length: float
) -> PackedVector2Array:
	var out := over.duplicate()
	var at := over[over.size() - 1]
	var heading := (at - over[over.size() - 2]).angle()
	var lying := gravity.normalized().y < -0.7
	var back_y := under - DRAPE_CLEAR_M
	# where it turns to: down to the table, or round to run along the back (+z)
	var aim := -PI / 2.0 if lying else 0.0
	var turn := wrapf(aim - heading, -PI, PI)
	if not lying and turn < 0.0:
		turn += TAU  # round by the back: over the top and down, never up
	# an even bend that comes out level with the back: turning from heading h to level drops
	# R (1 - cos h)
	var bend := DRAPE_BEND_M
	if not lying:
		var radius := (at.y - back_y) / maxf(1.0 - cos(heading), 0.1)
		bend = maxf(radius, 0.004) * absf(turn)
	var left := length
	for i in over.size() - 1:
		left -= over[i].distance_to(over[i + 1])
	var turned := 0.0
	var settled := false  # lying along the board's back, or on the table
	while left > 0.0:
		var step := minf(DRAPE_STEP_M, left)
		if not settled and absf(turned) < absf(turn):
			var d := signf(turn) * minf(absf(turn) - absf(turned), absf(turn) * step / bend)
			heading += d
			turned += d
		at += Vector2.from_angle(heading) * step
		if not lying and at.x > edge - DRAPE_CLEAR_M and at.y < 0.0 and at.y >= back_y:
			if not settled and at.y > back_y:
				at.y = back_y  # reached the board's back: it lies along it, never through it
			heading = 0.0
			settled = true
		if lying and at.y < under + DRAPE_CLEAR_M:
			at.y = under + DRAPE_CLEAR_M  # on the table: it runs on flat, away from the board
			heading = PI
			settled = true
		out.append(at)
		left -= step
	return out


## Turn [param page] over the hinge ([param forward]) or back down onto the page, its back
## printed with [param back] (a book's leaf; null shows the front through). It stays where the
## turn ends until [method done].
func turn(page: Texture2D, forward: bool, back: Texture2D = null) -> void:
	busy = true
	_print(page, back, 0.1)
	_material.set_shader_parameter(&"turn", 0.0 if forward else 1.0)
	visible = true
	_aim(true)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_material, "shader_parameter/turn", 1.0 if forward else 0.0, duration)
	await tween.finished


## Lie at rest, turned over, its back blank paper (a pile of turned pages).
func rest() -> void:
	_print(null, null, 0.0)
	_material.set_shader_parameter(&"turn", 1.0)
	if not visible:
		visible = true
		_aim(true)


## Take the sheet away.
func done() -> void:
	visible = false
	busy = false


func _process(_delta: float) -> void:
	if visible:
		_aim()


## Make the rest pose again if gravity pulls another way than it was made for ([param force]:
## always).
func _aim(force := false) -> void:
	if not rest_shape.is_valid():
		return
	var g := Vector2(0.0, -1.0)
	if follow_gravity:
		var g3 := (global_basis.inverse() * Vector3.DOWN).normalized()
		g = Vector2(g3.z, g3.y)
	if not force and _gravity.is_finite() and g.distance_to(_gravity) < 0.03:
		return
	_gravity = g
	var at := rest_points(g)
	var dir := PackedVector2Array()
	for i in STRIPS + 1:
		dir.append((at[mini(i + 1, STRIPS)] - at[maxi(i - 1, 0)]).normalized())
	_material.set_shader_parameter(&"rest_at", at)
	_material.set_shader_parameter(&"rest_dir", dir)
	_material.set_shader_parameter(&"rise", dir[0].angle())


## [param points] smoothed (corners cut, ends kept) and laid along the sheet: the point at each
## strip edge, the sheet running on straight past their end.
func _along(points: PackedVector2Array) -> PackedVector2Array:
	var line := points
	for _round in SMOOTHING:
		var cut := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			cut.append(line[i].lerp(line[i + 1], 0.25))
			cut.append(line[i].lerp(line[i + 1], 0.75))
		cut.append(line[line.size() - 1])
		line = cut
	var out := PackedVector2Array()
	var seg := 0
	var seg_start := 0.0  # distance along the line where segment seg starts
	for k in STRIPS + 1:
		var s := _length * k / STRIPS
		while seg < line.size() - 2 and seg_start + line[seg].distance_to(line[seg + 1]) < s:
			seg_start += line[seg].distance_to(line[seg + 1])
			seg += 1
		var d := (line[seg + 1] - line[seg]).normalized()
		out.append(line[seg] + d * (s - seg_start))
	return out


func _print(page: Texture2D, back: Texture2D, show_through: float) -> void:
	_material.set_shader_parameter(&"page", page)
	_material.set_shader_parameter(&"back_page", back)
	_material.set_shader_parameter(&"back_printed", back != null)
	_material.set_shader_parameter(&"show_through", show_through)


## The UVs at the quad's corners (bounds [param lo]..[param hi]): [lo.x lo.z, hi.x lo.z,
## lo.x hi.z, hi.x hi.z].
static func _corner_uvs(
	lo: Vector3, hi: Vector3, verts: PackedVector3Array, uvs: PackedVector2Array
) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Vector3 in [lo, Vector3(hi.x, 0, lo.z), Vector3(lo.x, 0, hi.z), hi]:
		var best := 0
		for i in verts.size():
			if _flat(verts[i], c) < _flat(verts[best], c):
				best = i
		out.append(uvs[best])
	return out


## Distance from [param a] to [param b] seen from above.
static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The UV at [param p] on the quad: its [param corners]' UVs blended by where it lies.
static func _uv_at(p: Vector3, lo: Vector3, hi: Vector3, corners: Array[Vector2]) -> Vector2:
	var fx := inverse_lerp(lo.x, hi.x, p.x)
	var fz := inverse_lerp(lo.z, hi.z, p.z)
	return corners[0].lerp(corners[1], fx).lerp(corners[2].lerp(corners[3], fx), fz)
