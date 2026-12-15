extends SceneTree
## Builds the HQ's local defences: a dug two-man foxhole (the spoil thrown forward and to the sides
## as a parapet, cut spruce boughs over it, two courses of olive-drab sandbags on the front lip)
## saved as foxhole.tscn, and a run of triple-strand concertina wire on pickets.
##
##     <godot> --path src -s ../tools/position_generator.gd
##
## Needs a window (mesh data lives on the renderer). Writes into res://assets/models/positions/.

const OUT := "res://assets/models/positions/"
## Half size of a filled sandbag laid in a wall (length, height, width), and how many shapes.
const BAG := Vector3(0.28, 0.07, 0.16)
const BAG_SHAPES := 3
## Half size of the hole (x, z): two men side by side, facing -z.
const HOLE := Vector2(0.95, 0.4)
## Parapet height and how far the spoil spreads from the hole: front, sides, back.
const PEAK := Vector3(0.42, 0.28, 0.1)
const SPREAD := Vector3(1.5, 1.0, 0.55)
## Grid step of the spoil mesh, in metres.
const STEP := 0.05

var _rng := RandomNumberGenerator.new()
var _lumps := FastNoiseLite.new()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_rng.seed = 1983
	_lumps.seed = 1983
	_lumps.frequency = 2.2
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var wire_mat := StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.32, 0.31, 0.29)
	wire_mat.metallic = 0.8
	wire_mat.roughness = 0.45
	wire_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(wire_mat, OUT + "wire.tres", ResourceSaver.FLAG_CHANGE_PATH)
	var picket_mat := StandardMaterial3D.new()
	picket_mat.albedo_color = Color(0.2, 0.22, 0.15)
	picket_mat.roughness = 0.7
	ResourceSaver.save(picket_mat, OUT + "picket.tres", ResourceSaver.FLAG_CHANGE_PATH)
	var wire := _concertina(wire_mat, picket_mat, 50.0)
	print("POS wire %d" % ResourceSaver.save(wire, OUT + "concertina_50m.res"))
	var scene := PackedScene.new()
	var root := _foxhole()
	print("POS foxhole pack %d" % scene.pack(root))
	print("POS foxhole %d" % ResourceSaver.save(scene, OUT + "foxhole.tscn"))
	root.free()
	quit()


## Distance from (x, z) to the hole's rim (rounded corners); negative inside.
func _rim(x: float, z: float) -> float:
	var q := Vector2(absf(x), absf(z)) - HOLE + Vector2.ONE * 0.12
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 0.12


## Spoil height at local (x, z): 0 in the hole and out past the spoil, a steep inner face, then
## a long ragged slope away; front, sides and back blend by direction.
func _spoil(x: float, z: float) -> float:
	var d := _rim(x, z)
	if d <= 0.0:
		return 0.0
	var front := clampf(-z / (absf(x) + absf(z) + 0.001), 0.0, 1.0)
	var back := clampf(z / (absf(x) + absf(z) + 0.001), 0.0, 1.0)
	var heading := atan2(x, -z)
	var ragged := 1.0 + 0.35 * _lumps.get_noise_1d(heading * 3.0)
	var peak := lerpf(lerpf(PEAK.y, PEAK.x, front), PEAK.z, back) * (ragged * 0.5 + 0.5)
	var spread := lerpf(lerpf(SPREAD.y, SPREAD.x, front), SPREAD.z, back) * ragged
	var top := 0.18 + 0.1 * front
	var h := peak * (smoothstep(0.0, top, d) if d < top else 1.0 - smoothstep(top, spread, d))
	# clods and shovel-loads: lumpy, never a smooth berm
	var lumps := 0.07 * _lumps.get_noise_2d(x, z) + 0.025 * _lumps.get_noise_2d(x * 6.0, z * 6.0)
	h += lumps * smoothstep(0.0, 0.1, d) * (1.0 - smoothstep(spread * 0.6, spread, d))
	return maxf(h, 0.0)


func _foxhole() -> Node3D:
	var root := Node3D.new()
	root.name = "Foxhole"
	var spoil := MeshInstance3D.new()
	spoil.name = "Spoil"
	spoil.mesh = _spoil_mesh()
	_own(root, spoil)
	var boughs := MeshInstance3D.new()
	boughs.name = "Boughs"
	boughs.mesh = _boughs()
	_own(root, boughs)
	# two courses of bags along the front lip, the top course over the joints below
	var bag_mat := load(OUT + "sandbag.tres") as Material
	var shapes: Array[ArrayMesh] = []
	for i in BAG_SHAPES:
		shapes.append(_sandbag(i + 1))
		shapes[i].surface_set_material(0, bag_mat)
		ResourceSaver.save(shapes[i], OUT + "sandbag_%d.res" % (i + 1))
		shapes[i] = ResourceLoader.load(
			OUT + "sandbag_%d.res" % (i + 1), "", ResourceLoader.CACHE_MODE_REPLACE
		)
	var course_y: Array[float] = []
	var row: Array[Vector3] = []
	for k in 4:
		var x := (k - 1.5) * BAG.x * 2.0
		var y := _spoil(x, -0.62) - 0.035
		course_y.append(y)
		row.append(Vector3(x, y, -0.62))
	for k in 3:
		var y := maxf(course_y[k], course_y[k + 1]) + BAG.y * 1.75
		row.append(Vector3((k - 1.0) * BAG.x * 2.0, y, -0.6))
	for i in row.size():
		var bag := MeshInstance3D.new()
		bag.name = "Sandbag%d" % (i + 1)
		bag.mesh = shapes[i % BAG_SHAPES]
		var yaw := _rng.randf_range(-0.07, 0.07) + (PI if i % 2 else 0.0)
		var tilt := Basis(Vector3.FORWARD, _rng.randf_range(-0.05, 0.05))
		bag.transform = Transform3D(Basis(Vector3.UP, yaw) * tilt, row[i])
		_own(root, bag)
	return root


func _own(root: Node, node: Node) -> void:
	root.add_child(node)
	node.owner = root


## The spoil as a height grid, sunk 1.5 cm so its edge goes under the ground plane; the hole floor
## stays 3 cm above the ground (closer, they flicker), dark.
func _spoil_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := Vector2(-HOLE.x - SPREAD.y, -HOLE.y - SPREAD.x)
	var hi := Vector2(HOLE.x + SPREAD.y, HOLE.y + SPREAD.z)
	var nx := int((hi.x - lo.x) / STEP) + 1
	var nz := int((hi.y - lo.y) / STEP) + 1
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for j in nz:
		for i in nx:
			var x := lo.x + i * STEP
			var z := lo.y + j * STEP
			var h := _spoil(x, z)
			var d := _rim(x, z)
			# in and at the hole the floor stays just above the ground plane, dark
			var at_hole := d < 0.05
			pts.append(Vector3(x, maxf(h, 0.03) if at_hole else h - 0.015, z))
			# rgb: shade, darkening down the inner face to the floor; a: soil (1) fading, patchy,
			# into the forest floor it was thrown on (0)
			var shade := lerpf(0.06, 1.0, smoothstep(-0.05, 0.22, d))
			var patchy := 0.5 + 0.5 * _lumps.get_noise_2d(x * 3.0 + 40.0, z * 3.0)
			var soil := smoothstep(0.0, 0.05 + 0.1 * patchy, h)
			cols.append(Color(shade, shade, shade, 1.0 if at_hole else soil))
	for j in nz - 1:
		for i in nx - 1:
			var k := j * nx + i
			var quad: Array[int] = [k, k + 1, k + nx + 1, k + nx]
			if quad.all(func(v: int) -> bool: return pts[v].y < 0.0):
				continue
			for v: int in [quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]:
				st.set_color(cols[v])
				st.set_uv(Vector2(pts[v].x, pts[v].z))
				st.add_vertex(pts[v])
	st.generate_normals()
	st.set_material(load(OUT + "spoil.tres") as Material)
	return st.commit()


## A filled woven sandbag laid flat: a flattened tube that bulges in the middle, gathered at the
## tied end into a knot folded under, pressed flat into a seam with corner ears at the sewn end,
## creased and slack, its bottom and top pressed flat by the courses. Vertex colour: dirt and
## shade (creases, underside).
func _sandbag(shape: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1983 + shape
	var creases := FastNoiseLite.new()
	creases.seed = shape
	creases.frequency = 1.0
	var rings := 48
	var around := 40
	var length := rng.randf_range(0.94, 1.06)
	var fill := rng.randf_range(0.9, 1.1)
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for i in rings + 1:
		var u := float(i) / rings
		var tie := 1.0 - minf(u / 0.14, 1.0)
		var knot := sqrt(1.0 - tie * tie)
		var seam := smoothstep(0.86, 1.0, u)
		var h := BAG.y * fill * knot * cos(seam * PI * 0.5) * (1.0 + 0.1 * sin(u * PI))
		var w := BAG.z * lerpf(0.0, 1.0, sqrt(knot)) * (1.0 + 0.05 * seam - 0.04 * fill)
		var x := lerpf(-BAG.x, BAG.x, u) * length
		for j in around + 1:
			var a := TAU * j / around
			var c := cos(a)
			var sn := sin(a)
			var y := h * signf(sn) * pow(absf(sn), 0.75)
			var z := w * signf(c) * pow(absf(c), 0.45)
			# pressed flat where it lies on the course below and where the next one lies on it
			y = clampf(y, -h * 0.78, h * 0.88)
			var fold := creases.get_noise_2d(u * 9.0, j * 1.1) * (0.008 + 0.016 * tie)
			var slack := creases.get_noise_2d(u * 3.0 + 30.0, j * 0.35) * 0.014 * (1.0 - seam)
			var out := Vector3(0.0, y / maxf(h, 0.001), z / maxf(w, 0.001)).normalized()
			var p := Vector3(x, y + BAG.y * 0.78 - 0.3 * BAG.y * tie, z) + out * (fold + slack)
			pts.append(p)
			var low := 1.0 - smoothstep(0.0, BAG.y * 0.9, p.y)
			var shade := clampf(0.9 + fold * 25.0, 0.6, 1.05) * lerpf(1.0, 0.7, low)
			cols.append(Color(shade, shade * lerpf(1.0, 0.93, low), shade * lerpf(1.0, 0.82, low)))
			uvs.append(Vector2(x / 0.25, float(j) / around * 0.9 / 0.25))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings:
		for j in around:
			var k := i * (around + 1) + j
			for v: int in [k, k + 1, k + around + 1, k + 1, k + around + 2, k + around + 1]:
				st.set_color(cols[v])
				st.set_uv(uvs[v])
				st.add_vertex(pts[v])
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Cut spruce boughs laid over the front and sides: branch cards bent over the spoil, arched across.
func _boughs() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 15:
		var around := lerpf(-2.4, 2.4, float(i) / 14.0) + _rng.randf_range(-0.2, 0.2)
		var start := Vector2(sin(around) * 1.0, -cos(around) * 0.6) * _rng.randf_range(0.9, 1.3)
		var heading := around + _rng.randf_range(-0.7, 0.7)
		var dir := Vector2(sin(heading), -cos(heading))
		var length := _rng.randf_range(0.7, 1.15)
		var width := _rng.randf_range(0.35, 0.5)
		var side := Vector2(-dir.y, dir.x)
		var tint := Color(0.72, 0.72, 0.6).darkened(_rng.randf_range(0.0, 0.25))
		var segs := 5
		var grid: Array[Vector3] = []
		for a in segs + 1:
			for b in 3:
				var u := float(a) / segs
				var v := float(b) / 2.0
				var p := start + dir * u * length + side * (v - 0.5) * width
				var arch := 0.05 * (1.0 - absf(v - 0.5) * 2.0) * (1.0 - u * 0.5)
				grid.append(Vector3(p.x, _spoil(p.x, p.y) + 0.03 + arch, p.y))
		for a in segs:
			for b in 2:
				var k := a * 3 + b
				var quad: Array[int] = [k, k + 1, k + 4, k + 3]
				for idx: int in [quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]:
					st.set_color(tint)
					st.set_uv(Vector2(float(idx / 3) / segs, float(idx % 3) / 2.0))
					st.add_vertex(grid[idx])
	st.generate_normals()
	st.set_material(load("res://assets/models/trees/spruce/needles.tres") as Material)
	return st.commit()


## Two coils side by side with a third on top, along x, and pickets every 4 m.
func _concertina(wire: Material, picket: Material, length: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.45
	for coil: Vector3 in [Vector3(0, r, -0.46), Vector3(0, r, 0.46), Vector3(0, r * 2.55, 0)]:
		var pitch := 0.32
		var steps := int(length / pitch * 14)
		var prev := Vector3.ZERO
		for i in steps + 1:
			var t := float(i) / 14.0 * TAU
			var x := -length * 0.5 + float(i) / steps * length
			# coils sag and splay a little, never perfectly round
			var rr := r * (1.0 + 0.08 * sin(t * 0.37 + coil.z * 5.0))
			var p := coil + Vector3(x, cos(t) * rr, sin(t) * rr)
			if i > 0:
				_strand(st, prev, p, 0.0045)
			prev = p
	st.set_material(wire)
	st.commit(mesh)
	var ps := SurfaceTool.new()
	ps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := -length * 0.5
	while x <= length * 0.5:
		for z: float in [-0.46, 0.46]:
			_post(ps, Vector3(x + _rng.randf_range(-0.2, 0.2), 0, z), 1.25)
		x += 4.0
	ps.set_material(picket)
	ps.commit(mesh)
	return mesh


## A thin three-sided tube from [param a] to [param b].
func _strand(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a).normalized()
	var s := d.cross(Vector3.UP).normalized()
	if s.length_squared() < 0.5:
		s = Vector3.RIGHT
	var u := s.cross(d)
	var ring: Array[Vector3] = [s * w, (-s * 0.5 + u * 0.87) * w, (-s * 0.5 - u * 0.87) * w]
	for k in 3:
		var o0 := ring[k]
		var o1 := ring[(k + 1) % 3]
		var n := (o0 + o1).normalized()
		for p: Vector3 in [a + o0, b + o0, b + o1, a + o0, b + o1, a + o1]:
			st.set_normal(n)
			st.add_vertex(p)


## An angle-iron picket: two thin plates at right angles.
func _post(st: SurfaceTool, base: Vector3, h: float) -> void:
	for plate: Vector3 in [Vector3(0.05, h, 0.006), Vector3(0.006, h, 0.05)]:
		var c := base + Vector3(0, h * 0.5, 0)
		var hs := plate * 0.5
		for axis in 3:
			for sgn: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = sgn
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = hs[(axis + 1) % 3]
				var v := Vector3.ZERO
				v[(axis + 2) % 3] = hs[(axis + 2) % 3]
				var f := c + n * hs[axis]
				var q: Array[Vector3] = [f - u - v, f + u - v, f + u + v, f - u + v]
				var order: Array[int] = [0, 2, 1, 0, 3, 2]
				if sgn < 0.0:
					order = [0, 1, 2, 0, 2, 3]
				for k in order:
					st.set_normal(n)
					st.add_vertex(q[k])
