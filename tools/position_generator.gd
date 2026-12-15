extends SceneTree
## Builds the HQ's local defences and stores as single meshes: a sandbagged two-man fighting
## position (a U of bags, three layers, open at the back), a run of triple-strand concertina wire on
## pickets, and a 200 l fuel drum in the vehicles' olive paint.
##
##     <godot> --path src -s ../tools/position_generator.gd
##
## Needs a window (mesh data lives on the renderer). Writes into res://assets/models/positions/.

const OUT := "res://assets/models/positions/"
## A sandbag's half size (length, height, width) in metres.
const BAG := Vector3(0.3, 0.075, 0.17)

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_rng.seed = 1983
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var bag_mat := StandardMaterial3D.new()
	bag_mat.albedo_texture = load("res://assets/textures/props/hessian_380/hessian_380_diff_1k.jpg")
	bag_mat.normal_enabled = true
	bag_mat.normal_texture = load(
		"res://assets/textures/props/hessian_380/hessian_380_nor_gl_1k.jpg"
	)
	bag_mat.albedo_color = Color(0.62, 0.55, 0.4)
	bag_mat.roughness = 1.0
	bag_mat.vertex_color_use_as_albedo = true
	ResourceSaver.save(bag_mat, OUT + "sandbag.tres", ResourceSaver.FLAG_CHANGE_PATH)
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
	print(
		(
			"POS fighting %d"
			% ResourceSaver.save(_fighting_position(bag_mat), OUT + "fighting_position.res")
		)
	)
	print(
		(
			"POS wire %d"
			% ResourceSaver.save(
				_concertina(wire_mat, picket_mat, 50.0), OUT + "concertina_50m.res"
			)
		)
	)
	print("POS drum %d" % ResourceSaver.save(_drum(), OUT + "fuel_drum.res"))
	quit()


## A drum: shell, two rolling hoops and a lid with its bung.
func _drum() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.29
	var h := 0.88
	var sides := 20
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n := (d0 + d1).normalized()
		var rings: Array[Vector2] = [
			Vector2(0.0, r),
			Vector2(0.29, r),
			Vector2(0.3, r + 0.012),
			Vector2(0.33, r + 0.012),
			Vector2(0.34, r),
			Vector2(0.54, r),
			Vector2(0.55, r + 0.012),
			Vector2(0.58, r + 0.012),
			Vector2(0.59, r),
			Vector2(h, r),
		]
		for k in rings.size() - 1:
			var lo := rings[k]
			var hi := rings[k + 1]
			var lo_y := lo.x * h / 0.88
			var hi_y := hi.x * h / 0.88
			var quad: Array[Vector3] = [
				d0 * lo.y + Vector3(0, lo_y, 0),
				d1 * lo.y + Vector3(0, lo_y, 0),
				d1 * hi.y + Vector3(0, hi_y, 0),
				d0 * hi.y + Vector3(0, hi_y, 0),
			]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_uv(Vector2(float(i) / sides, quad[idx].y))
				st.add_vertex(quad[idx])
		for p: Vector3 in [Vector3(0, h, 0), d1 * r + Vector3(0, h, 0), d0 * r + Vector3(0, h, 0)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
	st.set_material(load("res://assets/models/vehicles/paint_plain.tres") as Material)
	return st.commit()


## Bags along an arc in front (toward -z) and down both sides, staggered layer on layer.
func _fighting_position(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := 1.15
	for layer in 3:
		var y := BAG.y + layer * BAG.y * 1.85
		var r := radius - layer * 0.05
		var step := (BAG.x * 2.0 - 0.02) / r
		var a := -1.95 + (step * 0.5 if layer % 2 else 0.0)
		while a <= 1.95:
			var p := Vector3(sin(a) * r, y, -cos(a) * r)
			var b := Basis(Vector3.UP, -a + _rng.randf_range(-0.06, 0.06))
			b = b * Basis(Vector3.FORWARD, _rng.randf_range(-0.04, 0.04))
			_bag(st, Transform3D(b, p), _rng.randf_range(0.8, 1.0))
			# a second row behind the first on the front, where fire comes from
			if absf(a) < 0.9 and layer < 2:
				_bag(st, Transform3D(b, p * ((r - 0.36) / r) + Vector3(0, 0.0, 0)), 0.85)
			a += step
	# the hole: a dark pit floor just below the ground, seen over the parapet
	var pit := Color(0.05, 0.04, 0.03)
	var half := Vector3(0.9, 0, 0.35)
	for q: Array in [[Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]]:
		var pts: Array[Vector3] = []
		for v: Vector3 in q:
			pts.append(v * half + Vector3(0, 0.005, -0.15))
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_color(pit)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(pts[k].x, pts[k].z))
			st.add_vertex(pts[k])
	st.set_material(mat)
	st.generate_tangents()
	return st.commit()


## A sandbag: a rounded box (superellipsoid) slightly squashed and uneven.
func _bag(st: SurfaceTool, xf: Transform3D, shade: float) -> void:
	var rings := 6
	var segs := 12
	var grid: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for i in rings + 1:
		var v := PI * i / rings - PI * 0.5
		for j in segs + 1:
			var u := TAU * j / segs
			var c := Vector3(cos(v) * cos(u), sin(v), cos(v) * sin(u))
			var p := Vector3(_shape(c.x), _shape(c.y), _shape(c.z)) * BAG
			p.y -= 0.02 * absf(p.x) / BAG.x  # ends sag
			grid.append(xf * p)
			normals.append((xf.basis * (c / BAG)).normalized())
	var col := Color(shade, shade, shade)
	for i in rings:
		for j in segs:
			var k0 := i * (segs + 1) + j
			var quad: Array[int] = [k0, k0 + 1, k0 + segs + 2, k0 + segs + 1]
			for k: int in [0, 1, 2, 0, 2, 3]:
				var idx := quad[k]
				st.set_color(col)
				st.set_normal(normals[idx])
				st.set_uv(Vector2(float(idx % (segs + 1)) / segs, float(idx / (segs + 1)) / rings))
				st.add_vertex(grid[idx])


func _shape(c: float) -> float:
	return signf(c) * pow(absf(c), 0.35)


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
