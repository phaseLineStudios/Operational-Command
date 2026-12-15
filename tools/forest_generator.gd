extends SceneTree
## Builds the table's forest meshes: Norway spruces (a tapered trunk, whorls of drooping branch
## cards with needles drawn in spruce_branch.png, dead stubs below the live crown) at two levels of
## detail, a solid shadow stand-in and a picture for far tiles (impostor.gdshader) per tree; and a
## tuft of wavy hair-grass (grass_tuft.png).
##
##     <godot> --path src -s ../tools/forest_generator.gd
##
## The pictures come out as <name>_impostor_raw.png: bleed their edges into <name>_impostor.png.
##
## Needs a window (mesh data lives on the renderer). Writes into res://assets/models/trees/spruce/.

const OUT := "res://assets/models/trees/spruce/"
## name, seed, live crown starts at this share of the height, branch length at the crown's base
const KINDS := [
	["spruce_a", 3, 0.42, 3.4],
	["spruce_b", 8, 0.5, 3.0],
	["spruce_c", 21, 0.36, 3.7],
	["spruce_young", 5, 0.02, 2.6],
]
const HEIGHT := 24.0

var _needles: StandardMaterial3D
var _bark: StandardMaterial3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_needles = StandardMaterial3D.new()
	_needles.albedo_texture = load(OUT + "spruce_branch.png")
	_needles.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_needles.alpha_scissor_threshold = 0.45
	_needles.cull_mode = BaseMaterial3D.CULL_DISABLED
	_needles.vertex_color_use_as_albedo = true
	_needles.roughness = 0.85
	_needles.backlight_enabled = true
	_needles.backlight = Color(0.12, 0.16, 0.08)
	_needles.metallic_specular = 0.25
	_needles.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ResourceSaver.save(_needles, OUT + "needles.tres")
	_needles = load(OUT + "needles.tres")
	_bark = StandardMaterial3D.new()
	_bark.albedo_texture = load("res://assets/textures/props/pine_bark/pine_bark_diff_1k.jpg")
	_bark.normal_enabled = true
	_bark.normal_texture = load("res://assets/textures/props/pine_bark/pine_bark_nor_gl_1k.jpg")
	_bark.vertex_color_use_as_albedo = true
	_bark.roughness = 0.95
	ResourceSaver.save(_bark, OUT + "bark.tres")
	_bark = load(OUT + "bark.tres")
	_save_tuft()
	for kind: Array in KINDS:
		var kind_name: String = kind[0]
		var seed_value: int = kind[1]
		var crown_base: float = kind[2]
		var base_length: float = kind[3]
		for lod in 2:
			var mesh := _tree(seed_value, crown_base, base_length, lod)
			print(
				(
					"SPRUCE %s lod%d: %d err"
					% [
						kind_name,
						lod,
						ResourceSaver.save(mesh, "%s%s_lod%d.res" % [OUT, kind_name, lod])
					]
				)
			)
		var shadow := _shadow(seed_value, crown_base, base_length)
		print(
			(
				"SPRUCE %s shadow: %d err"
				% [kind_name, ResourceSaver.save(shadow, "%s%s_shadow.res" % [OUT, kind_name])]
			)
		)
		await _impostor(kind_name)
	quit()


func _tree(seed_value: int, crown_base: float, base_length: float, lod: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height := HEIGHT * rng.randf_range(0.9, 1.05)
	_trunk(bark, height, 10 if lod == 0 else 6)
	var step := 0.38 if lod == 0 else 0.75
	var y := minf(0.06, crown_base) * height + 0.2
	while y < height - 0.3:
		var f := y / height
		var per_whorl := rng.randi_range(4, 6) if lod == 0 else 4
		var turn := rng.randf() * TAU
		for i in per_whorl:
			var az := turn + TAU * i / per_whorl + rng.randf_range(-0.3, 0.3)
			var dir := Vector3(cos(az), 0.0, sin(az))
			var base := Vector3(0, y + rng.randf_range(-0.1, 0.1), 0)
			if f < crown_base:
				if lod == 0 and rng.randf() < 0.7:
					_stub(bark, base, dir, rng.randf_range(0.3, 1.3) * (1.0 - f), rng)
				continue
			var crown := (f - crown_base) / (1.0 - crown_base)
			var length := base_length * pow(1.0 - crown, 0.85) * rng.randf_range(0.8, 1.1) + 0.35
			var shade := lerpf(0.5, 1.0, crown * 0.7 + 0.3 * rng.randf())
			_branch(leaves, base, dir, length, 1.0 - crown, lod, shade, rng)
		y += step * rng.randf_range(0.85, 1.15)
	var mesh := ArrayMesh.new()
	bark.generate_tangents()
	bark.set_material(_bark)
	bark.commit(mesh)
	leaves.set_material(_needles)
	leaves.commit(mesh)
	return mesh


## A solid stand-in that only casts the tree's shadow: a star of branch fingers per tier (opaque
## geometry is far cheaper in the shadow map than cut-out cards) and a four-sided trunk.
func _shadow(seed_value: int, crown_base: float, base_length: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var height := HEIGHT * rng.randf_range(0.9, 1.05)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_trunk(st, height, 4)
	var y := crown_base * height
	while y < height - 0.5:
		var crown := (y / height - crown_base) / (1.0 - crown_base)
		var reach := base_length * pow(1.0 - crown, 0.85) * 0.9 + 0.3
		var fingers := 7
		var turn := rng.randf() * TAU
		var centre := Vector3(0, y, 0)
		for i in fingers:
			var a0 := turn + TAU * i / fingers
			var tip := Vector3(cos(a0), 0, sin(a0)) * reach * rng.randf_range(0.8, 1.05)
			tip.y = -reach * 0.25
			var side := Vector3(-sin(a0), 0, cos(a0)) * reach * 0.22
			for p: Vector3 in [
				centre + side * 0.4,
				centre + tip,
				centre - side * 0.4,
				centre + tip * 0.45 + side,
				centre + tip,
				centre + tip * 0.45 - side
			]:
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
		y += 1.1 * rng.randf_range(0.85, 1.15)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


func _save_tuft() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(OUT + "grass_tuft.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	mat.backlight_enabled = true
	mat.backlight = Color(0.2, 0.22, 0.1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var a := PI * i / 3.0 + 0.3
		var half := Vector3(cos(a), 0, sin(a)) * 0.5
		var up := Vector3(0, 0.5, 0)
		var quad: Array[Vector3] = [-half, half, half + up, -half + up]
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[k])
			st.add_vertex(quad[k])
	st.set_material(mat)
	print("TUFT %d err" % ResourceSaver.save(st.commit(), OUT + "grass_tuft.res"))


func _trunk(st: SurfaceTool, height: float, sides: int) -> void:
	var rings := 14
	for r in rings:
		for s in sides:
			var quad: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for corner: Vector2i in [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)
			]:
				var yy := height * float(r + corner.y) / rings
				var a := TAU * float(s + corner.x) / sides
				var radius := 0.26 * pow(1.0 - yy / height, 1.1) + 0.012
				radius *= 1.0 + 0.35 * maxf(0.0, 1.0 - yy / 0.6)
				quad.append(Vector3(cos(a) * radius, yy, sin(a) * radius))
				uvs.append(Vector2(2.0 * float(s + corner.x) / sides, yy / 1.5))
			for k: int in [0, 2, 1, 0, 3, 2]:
				var n := Vector3(quad[k].x, 0.0, quad[k].z).normalized()
				st.set_color(Color(0.5, 0.42, 0.36))
				st.set_normal(n)
				st.set_uv(uvs[k])
				st.add_vertex(quad[k])


## A dead branch: a thin, drooping three-sided stick.
func _stub(
	st: SurfaceTool, base: Vector3, dir: Vector3, length: float, rng: RandomNumberGenerator
) -> void:
	var tip := base + dir * length + Vector3(0, -length * rng.randf_range(0.1, 0.45), 0)
	var side := dir.cross(Vector3.UP).normalized()
	var r := 0.018
	var ring: Array[Vector3] = [
		Vector3.UP * r,
		side * r * 0.87 - Vector3.UP * r * 0.5,
		-side * r * 0.87 - Vector3.UP * r * 0.5
	]
	for i in 3:
		var a := ring[i]
		var b := ring[(i + 1) % 3]
		var n := (a + b).normalized()
		for p: Vector3 in [base + a, base + b, tip, base + b, tip + b * 0.2, tip]:
			st.set_color(Color(0.42, 0.4, 0.39))
			st.set_normal(n)
			st.set_uv(Vector2(0.1, p.y / 1.5))
			st.add_vertex(p)


## A live branch: one or two cards along a curve that droops and turns up at the tip.
func _branch(
	st: SurfaceTool,
	base: Vector3,
	dir: Vector3,
	length: float,
	low: float,
	lod: int,
	shade: float,
	rng: RandomNumberGenerator
) -> void:
	var segments := 4 if lod == 0 else 2
	var droop := length * (0.12 + 0.3 * low)
	var side := dir.cross(Vector3.UP).normalized()
	var cards: Array[float] = [rng.randf_range(-0.25, 0.25)]
	if lod == 0:
		cards.append(cards[0] + PI / 3.0)
	var width := length * (0.5 if lod == 0 else 0.62)
	for roll in cards:
		var across := (side * cos(roll) + Vector3.UP * sin(roll)) * width * 0.5
		var points: Array[Vector3] = []
		for i in segments + 1:
			var t := float(i) / segments
			var p := base + dir * length * t
			p.y += -droop * sin(PI * t * 0.85) + length * 0.08 * t * t * t
			points.append(p)
		for i in segments:
			var t0 := float(i) / segments
			var t1 := float(i + 1) / segments
			var quad: Array[Vector3] = [
				points[i] - across,
				points[i] + across,
				points[i + 1] + across,
				points[i + 1] - across
			]
			var uvs: Array[Vector2] = [
				Vector2(t0, 1), Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 1)
			]
			for k: int in [0, 1, 2, 0, 2, 3]:
				var t := t0 if k < 2 else t1
				# lit as part of a rounded crown, not as a flat card
				var n := (dir + Vector3.UP * 0.45).normalized()
				st.set_color(Color.WHITE * lerpf(shade * 0.75, shade, t))
				st.set_normal(n)
				st.set_uv(uvs[k])
				st.add_vertex(quad[k])


func _impostor(kind_name: String) -> void:
	var mesh := load("%s%s_lod0.res" % [OUT, kind_name]) as Mesh
	var aabb := mesh.get_aabb()
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 1536)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	get_root().add_child(vp)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = aabb.size.y
	cam.position = Vector3(0, aabb.get_center().y, 60)
	cam.far = 200.0
	vp.add_child(cam)
	cam.current = true
	for i in 10:
		await process_frame
	vp.get_texture().get_image().save_png(
		ProjectSettings.globalize_path("%s%s_impostor_raw.png" % [OUT, kind_name])
	)
	print("IMPOSTOR %s %f %f %f" % [kind_name, aabb.size.y / 3.0, aabb.size.y, aabb.position.y])
	vp.queue_free()
