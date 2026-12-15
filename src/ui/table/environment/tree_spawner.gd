@tool
class_name TreeSpawner
extends Node3D
## Scatters trees over [member area_size] in the editor (the result is saved in the scene) with
## one multimesh per mesh and level of detail. At run time it only fills in if nothing was baked.

@export_group("Tree Meshes LOD")
## Close-up meshes.
@export var tree_meshes_lod0: Array[ArrayMesh] = []
## Middle-distance meshes.
@export var tree_meshes_lod1: Array[ArrayMesh] = []
## Far meshes.
@export var tree_meshes_lod2: Array[ArrayMesh] = []

@export_group("LOD Distances")
## LOD0 shows up to this distance in metres.
@export var lod0_distance := 50.0
## LOD1 shows up to this distance.
@export var lod1_distance := 100.0
## LOD2 shows up to this distance.
@export var lod2_distance := 200.0
## Fade between levels, in metres.
@export var lod_fade_margin := 10.0

@export_group("Distribution")
## Trees to place.
@export var tree_count := 300
## Size of the forest (x, z) in metres, centred on this node.
@export var area_size := Vector2(50, 50)
## 0 spreads trees evenly, 1 bunches them by noise.
@export_range(0.0, 1.0) var clustering := 0.5
## Least distance between two trees, in metres.
@export var min_tree_spacing := 2.5

@export_group("Variation")
## Random scale between x and y.
@export var scale_range := Vector2(0.8, 1.3)
## Seed for the same forest every time (0 = random).
@export var random_seed := 12345

@export_group("Ground Integration")
## Metres to sink trees into the ground.
@export var ground_sink := 0.1
## Random share of [member ground_sink] added or removed.
@export_range(0.0, 1.0) var sink_variation := 0.3
## Lean trees with the slope.
@export var align_to_slope := false
## Steeper ground (degrees) gets no tree when [member align_to_slope] is on.
@export_range(0.0, 45.0) var max_slope_angle := 15.0

@export_group("Terrain Integration")
## Ground to stand trees on (found by ray casts); null stands them at y = 0.
@export var terrain: MeshInstance3D
## Height added to every tree.
@export var height_offset := 0.0

@export_group("Editor")
## Scatter the trees again.
@export_tool_button("Regenerate") var regenerate_button := regenerate
## Remove the trees.
@export_tool_button("Clear") var clear_button := clear_trees


func _ready() -> void:
	if not Engine.is_editor_hint() and get_child_count() == 0:
		_build(_transforms())


## Scatter the trees again.
func regenerate() -> void:
	clear_trees()
	_build(_transforms())


## Remove the trees.
func clear_trees() -> void:
	for child in get_children():
		child.queue_free()


func _transforms() -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	if random_seed != 0:
		rng.seed = random_seed
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.05
	noise.seed = random_seed if random_seed != 0 else rng.randi()
	var half := area_size / 2.0
	var out: Array[Transform3D] = []
	for attempt in tree_count * 20:
		if out.size() >= tree_count:
			break
		var p := Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y))
		var dense := (noise.get_noise_2d(p.x, p.y) + 1.0) / 2.0
		if rng.randf() > lerpf(1.0, dense, clustering) or _crowded(out, p):
			continue
		var ground := _ground(p)
		var t := Transform3D().rotated(Vector3.UP, rng.randf() * TAU)
		if align_to_slope and ground.normal != Vector3.UP:
			var angle := Vector3.UP.angle_to(ground.normal)
			if angle > deg_to_rad(max_slope_angle):
				continue
			t = t.rotated(Vector3.UP.cross(ground.normal).normalized(), angle)
		t = t.scaled(Vector3.ONE * rng.randf_range(scale_range.x, scale_range.y))
		var sink := ground_sink + rng.randf_range(-sink_variation, sink_variation) * ground_sink
		t.origin = Vector3(p.x, ground.d + height_offset - sink, p.y)
		out.append(t)
	if out.size() < tree_count:
		push_warning("TreeSpawner: placed %d of %d trees" % [out.size(), tree_count])
	return out


func _crowded(placed: Array[Transform3D], p: Vector2) -> bool:
	return placed.any(
		func(t: Transform3D) -> bool:
			return p.distance_to(Vector2(t.origin.x, t.origin.z)) < min_tree_spacing
	)


## The ground under [param p] (local x, z): its normal, and its height as [member Plane.d].
func _ground(p: Vector2) -> Plane:
	if terrain == null:
		return Plane(Vector3.UP, 0.0)
	var top := global_position + Vector3(p.x, 100, p.y)
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 200)
	)
	if hit.is_empty():
		return Plane(Vector3.UP, 0.0)
	return Plane(hit["normal"] as Vector3, (hit["position"] as Vector3).y)


func _build(transforms: Array[Transform3D]) -> void:
	var levels: Array[Array] = [
		[tree_meshes_lod0, 0.0, lod0_distance],
		[tree_meshes_lod1, lod0_distance, lod1_distance],
		[tree_meshes_lod2, lod1_distance, lod2_distance],
	]
	for lod in levels.size():
		var meshes: Array[ArrayMesh] = levels[lod][0]
		for m in meshes.size():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[m]
			var mine: Array[Transform3D] = []
			for i in range(m, transforms.size(), meshes.size()):
				mine.append(transforms[i])
			mm.instance_count = mine.size()
			for i in mine.size():
				mm.set_instance_transform(i, mine[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "TreeMultiMeshLOD%d%d" % [lod, m + 1]
			mmi.multimesh = mm
			mmi.visibility_range_begin = levels[lod][1]
			mmi.visibility_range_end = levels[lod][2]
			mmi.visibility_range_begin_margin = lod_fade_margin
			mmi.visibility_range_end_margin = lod_fade_margin
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DEPENDENCIES
			mmi.extra_cull_margin = 16384.0  # keeps shadows of culled trees
			# Shadows come from the lowest detail only (below): full detail in shadow passes
			# cost more than drawing the trees themselves.
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add(mmi)
			if lod == levels.size() - 1:
				var shadow := MultiMeshInstance3D.new()
				shadow.name = "TreeShadow%d" % (m + 1)
				shadow.multimesh = mm
				shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				shadow.visibility_range_end = lod2_distance
				shadow.extra_cull_margin = 16384.0
				_add(shadow)


func _add(mmi: MultiMeshInstance3D) -> void:
	add_child(mmi)
	if Engine.is_editor_hint():
		mmi.owner = get_tree().edited_scene_root
