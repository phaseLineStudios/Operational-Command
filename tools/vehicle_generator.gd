extends SceneTree
## Builds the vehicles around the HQ: an M151A2 jeep as US Army units in Germany had it in 1983,
## from boxes and cylinders (seen from 10 m and more, the silhouette and the paint carry it). It
## becomes a scene: a body mesh and its wheels.
##
##     <godot> --path src -s ../tools/vehicle_generator.gd
##
## Needs a window (mesh data lives on the renderer). Writes into res://assets/models/vehicles/.

const OUT := "res://assets/models/vehicles/"
## Turns a part's local x axis (cylinders run along x) to point along z.
const ALONG_Z := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
## Turns a part's local x axis to point up.
const ALONG_Y := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))

var _mats: Dictionary[String, Material] = {}
var _st: Dictionary[String, SurfaceTool] = {}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_make_materials()
	_m151()
	_save(
		"m151a2",
		0.37,
		0.2,
		[
			Vector3(0.68, 0, -1.08),
			Vector3(-0.68, 0, -1.08),
			Vector3(0.68, 0, 1.08),
			Vector3(-0.68, 0, 1.08),
		]
	)
	quit()


func _make_materials() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	var pattern := NoiseTexture2D.new()
	pattern.noise = noise
	pattern.seamless = true
	pattern.width = 256
	pattern.height = 256
	var paint := ShaderMaterial.new()
	paint.shader = load(OUT + "vehicle_paint.gdshader")
	paint.set_shader_parameter("pattern", pattern)
	_keep("paint", paint)
	var plain := paint.duplicate() as ShaderMaterial
	plain.set_shader_parameter("plain", true)
	_keep("paint_plain", plain)
	var canvas := StandardMaterial3D.new()
	canvas.albedo_texture = load("res://assets/textures/props/rough_linen/rough_linen_diff_1k.jpg")
	canvas.normal_enabled = true
	canvas.normal_texture = load(
		"res://assets/textures/props/rough_linen/rough_linen_nor_gl_1k.jpg"
	)
	canvas.albedo_color = Color(0.47, 0.43, 0.27)
	canvas.roughness = 0.95
	canvas.uv1_triplanar = true
	canvas.uv1_scale = Vector3(1.2, 1.2, 1.2)
	_keep("canvas", canvas)
	_keep("glass", _plain(Color(0.03, 0.035, 0.035), 0.08, 0.0))
	_keep("rubber", _plain(Color(0.05, 0.05, 0.05), 0.92, 0.0))
	_keep("steel", _plain(Color(0.07, 0.07, 0.065), 0.6, 0.4))
	# Headlights and the blackout markers; the traffic turns up the glow at night.
	var lamp := _plain(Color(0.5, 0.5, 0.46), 0.15, 0.0)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.72, 0.42)
	lamp.emission_energy_multiplier = 0.0
	_keep("lamp", lamp)


func _plain(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _keep(mat_name: String, m: Material) -> void:
	ResourceSaver.save(m, OUT + mat_name + ".tres", ResourceSaver.FLAG_CHANGE_PATH)
	_mats[mat_name] = m


func _m151() -> void:
	# chassis
	for x: float in [-0.4, 0.4]:
		_box("steel", Vector3(x, 0.45, 0), Vector3(0.08, 0.1, 3.0))
	for z: float in [-1.08, 1.08]:
		_cyl("steel", Vector3(0, 0.37, z), Basis(), 0.06, 1.2, 8)
	_box("paint", Vector3(0, 0.6, 0.1), Vector3(1.1, 0.24, 2.6))
	# tub, hood, fenders, grille, bumper
	_box("paint", Vector3(0, 0.89, 0.35), Vector3(1.56, 0.34, 2.0))
	_box("paint", Vector3(0, 0.9, -1.15), Vector3(1.24, 0.16, 1.0))
	for s: float in [-1.0, 1.0]:
		_box("paint", Vector3(s * 0.72, 0.86, -1.12), Vector3(0.34, 0.04, 1.06))
		_box("paint", Vector3(s * 0.88, 0.8, -1.12), Vector3(0.03, 0.12, 1.06))
	_box("paint", Vector3(0, 0.66, -1.66), Vector3(1.2, 0.4, 0.04))
	_box("steel", Vector3(0, 0.72, -1.685), Vector3(0.7, 0.24, 0.012))
	for i in 9:
		_box("paint", Vector3(-0.32 + i * 0.08, 0.72, -1.69), Vector3(0.03, 0.24, 0.014))
	for s: float in [-1.0, 1.0]:
		_cyl("lamp", Vector3(s * 0.47, 0.74, -1.69), ALONG_Z, 0.08, 0.05, 12)
		_box("lamp", Vector3(s * 0.62, 0.86, -1.67), Vector3(0.05, 0.03, 0.02))
		_box("lamp", Vector3(s * 0.62, 0.86, 1.36), Vector3(0.05, 0.03, 0.02))
	_box("paint", Vector3(0, 0.48, -1.72), Vector3(1.6, 0.14, 0.1))
	_box("paint", Vector3(0, 0.62, 1.38), Vector3(1.5, 0.1, 0.06))
	# windshield and soft top with plastic windows
	var lean := Basis(Vector3.RIGHT, deg_to_rad(-8.0))
	_box("paint", Vector3(0, 1.06, -0.64), Vector3(1.44, 0.05, 0.05), lean)
	_box("paint", Vector3(0, 1.45, -0.58), Vector3(1.44, 0.05, 0.05), lean)
	for s: float in [-1.0, 1.0]:
		_box("paint", Vector3(s * 0.7, 1.25, -0.61), Vector3(0.05, 0.42, 0.05), lean)
	_box("glass", Vector3(0, 1.25, -0.61), Vector3(1.36, 0.36, 0.015), lean)
	_box("canvas", Vector3(0, 1.43, 0.38), Vector3(1.54, 0.7, 1.9))
	_box("canvas", Vector3(0, 1.79, 0.38), Vector3(1.48, 0.04, 1.86))
	for s: float in [-1.0, 1.0]:
		_box("glass", Vector3(s * 0.775, 1.52, -0.05), Vector3(0.01, 0.26, 0.55))
		_box("glass", Vector3(s * 0.775, 1.52, 0.85), Vector3(0.01, 0.26, 0.45))
	_box("glass", Vector3(0, 1.52, 1.335), Vector3(1.0, 0.24, 0.01))
	# spare wheel, jerrycan, radio antenna
	_cyl("rubber", Vector3(-0.38, 0.95, 1.47), ALONG_Z, 0.36, 0.2, 18)
	_cyl("paint_plain", Vector3(-0.38, 0.95, 1.575), ALONG_Z, 0.2, 0.02, 12)
	_box("paint_plain", Vector3(0.42, 0.95, 1.47), Vector3(0.17, 0.47, 0.34))
	_box("steel", Vector3(-0.66, 1.1, 1.2), Vector3(0.08, 0.1, 0.08))
	_cyl("steel", Vector3(-0.66, 2.6, 1.2), ALONG_Y, 0.006, 3.0, 5)


## The wheel: lugged tyre on a painted rim, axis along x, the hub on the +x side.
func _wheel(r: float, w: float) -> ArrayMesh:
	var sides := 28
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var tread := r if i % 2 == 0 else r * 0.965
		var p0 := Vector3(0, cos(a0), sin(a0))
		var p1 := Vector3(0, cos(a1), sin(a1))
		var h := Vector3(w * 0.5, 0, 0)
		var n := (p0 + p1).normalized()
		_quad("rubber", [p0 * tread - h, p1 * tread - h, p1 * tread + h, p0 * tread + h], n)
		for sx: float in [-1.0, 1.0]:
			var side := Vector3(sx * w * 0.5, 0, 0)
			_quad(
				"rubber",
				[p0 * tread + side, p1 * tread + side, p1 * r * 0.62 + side, p0 * r * 0.62 + side],
				Vector3(sx, 0, 0)
			)
		var rim := Vector3(w * 0.3, 0, 0)
		_quad("paint_plain", [p0 * r * 0.62 + rim, p1 * r * 0.62 + rim, rim, rim], Vector3.RIGHT)
		_quad("paint_plain", [p0 * r * 0.62 - h, p1 * r * 0.62 - h, -h, -h], Vector3.LEFT)
	_cyl("steel", Vector3(w * 0.38, 0, 0), Basis(), r * 0.22, w * 0.2, 10)
	return _commit()


func _save(vehicle: String, radius: float, width: float, wheels: Array[Vector3]) -> void:
	var body := _commit()
	ResourceSaver.save(body, OUT + vehicle + "_body.res", ResourceSaver.FLAG_CHANGE_PATH)
	var wheel := _wheel(radius, width)
	ResourceSaver.save(wheel, OUT + vehicle + "_wheel.res", ResourceSaver.FLAG_CHANGE_PATH)
	var root := Node3D.new()
	root.name = vehicle.to_upper()
	root.set_meta(&"wheel_radius", radius)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = body
	root.add_child(mi)
	mi.owner = root
	for i in wheels.size():
		var w := MeshInstance3D.new()
		w.name = "Wheel%d" % (i + 1)
		w.mesh = wheel
		w.position = wheels[i] + Vector3(0, radius, 0)
		if wheels[i].x < 0.0:
			w.rotation.y = PI
		w.add_to_group(&"wheels", true)
		root.add_child(w)
		w.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	print("VEHICLE %s %d err" % [vehicle, ResourceSaver.save(scene, OUT + vehicle + ".tscn")])
	root.free()


func _tool(mat_name: String) -> SurfaceTool:
	if not _st.has(mat_name):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(_mats[mat_name])
		_st[mat_name] = st
	return _st[mat_name]


func _commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat_name: String in _st:
		var st := _st[mat_name]
		if mat_name == "canvas":
			st.generate_tangents()
		st.commit(mesh)
	_st.clear()
	return mesh


## One triangle, wound so its front faces along [param n] (Godot: clockwise is the front).
func _tri(mat_name: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	var st := _tool(mat_name)
	for p: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(p.x + p.z, p.y))
		st.add_vertex(p)


func _quad(mat_name: String, q: Array[Vector3], n: Vector3) -> void:
	_tri(mat_name, q[0], q[1], q[2], n)
	_tri(mat_name, q[0], q[2], q[3], n)


func _box(mat_name: String, c: Vector3, s: Vector3, b := Basis()) -> void:
	var h := s * 0.5
	for axis in 3:
		var u := Vector3.ZERO
		u[(axis + 1) % 3] = h[(axis + 1) % 3]
		var v := Vector3.ZERO
		v[(axis + 2) % 3] = h[(axis + 2) % 3]
		for sgn: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var f := n * h[axis]
			var q: Array[Vector3] = [f - u - v, f + u - v, f + u + v, f - u + v]
			for k in 4:
				q[k] = c + b * q[k]
			_quad(mat_name, q, (b * n).normalized())


## A cylinder along the local x axis of [param b], centred on [param c], with caps.
func _cyl(mat_name: String, c: Vector3, b: Basis, r: float, length: float, sides: int) -> void:
	var h := b * Vector3(length * 0.5, 0, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := b * Vector3(0, cos(a0), sin(a0)) * r
		var p1 := b * Vector3(0, cos(a1), sin(a1)) * r
		_quad(mat_name, [c + p0 - h, c + p1 - h, c + p1 + h, c + p0 + h], (p0 + p1).normalized())
		_tri(mat_name, c + h, c + p0 + h, c + p1 + h, h.normalized())
		_tri(mat_name, c - h, c + p0 - h, c + p1 - h, -h.normalized())
