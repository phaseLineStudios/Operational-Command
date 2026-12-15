@tool
class_name TreeSpawner
extends Node3D
## Scatters trees over [member area_size] in square tiles, each with one multimesh per mesh and
## level of detail, so far tiles draw cheap meshes and tiles out of view are skipped. Regenerate
## (in the editor) saves where the trees stand in [member placed]; the tiles are built from it on
## load and never saved, which keeps the scene small.

## Group of the props that keep trees off their ground (see [member clearings]).
const CLEARING_GROUP := &"tree_clearing"

@export_group("Tree Meshes LOD")
## Close-up meshes.
@export var tree_meshes_lod0: Array[Mesh] = []
## Middle-distance meshes.
@export var tree_meshes_lod1: Array[Mesh] = []
## Far meshes (flat pictures of the trees work: see impostor.gdshader).
@export var tree_meshes_lod2: Array[Mesh] = []
## Meshes that cast the shadows, one per tree mesh; none means no shadows.
@export var tree_meshes_shadow: Array[Mesh] = []

@export_group("LOD Distances")
## LOD0 shows up to this distance in metres.
@export var lod0_distance := 50.0
## LOD1 shows up to this distance.
@export var lod1_distance := 100.0
## LOD2 shows up to this distance.
@export var lod2_distance := 200.0
## Metres a tile may pass a level's distance before switching (stops flicker at the edge).
@export var lod_fade_margin := 10.0
## Trees cast shadows up to this distance.
@export var shadow_distance := 60.0
## Up to this distance the middle-distance meshes cast the shadows (finer, dearer than the shadow
## meshes); 0 leaves it all to the shadow meshes.
@export var near_shadow_distance := 0.0

@export_group("Distribution")
## Trees to place.
@export var tree_count := 300
## Size of the forest (x, z) in metres, centred on this node.
@export var area_size := Vector2(50, 50)
## 0 spreads trees evenly, 1 bunches them by noise.
@export_range(0.0, 1.0) var clustering := 0.5
## Least distance between two trees, in metres.
@export var min_tree_spacing := 2.5
## Side of a tile, in metres: each tile picks its level of detail on its own.
@export var tile_size := 20.0
## Areas (local x, z) left without trees. Props clear their own ground instead: a node in
## group [constant CLEARING_GROUP] with a [code]clearing_size[/code] meta (Vector2: its local
## x, z, centred) keeps trees out of that box, padded by half [member min_tree_spacing].
@export var clearings: Array[Rect2] = []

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

## Where the trees stand: one [Transform3D] per tree, set by [method regenerate].
@export_storage var placed: Array[Transform3D] = []


func _ready() -> void:
	_build(placed)


## Scatter the trees again.
func regenerate() -> void:
	clear_trees()
	placed = _transforms()
	_build(placed)


## Remove the trees.
func clear_trees() -> void:
	placed = []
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
	var grid: Dictionary[Vector2i, PackedVector2Array] = {}
	var props := _prop_clearings()
	for attempt in tree_count * 20:
		if out.size() >= tree_count:
			break
		var p := Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y))
		var dense := (noise.get_noise_2d(p.x, p.y) + 1.0) / 2.0
		if rng.randf() > lerpf(1.0, dense, clustering) or _crowded(grid, p):
			continue
		if clearings.any(func(r: Rect2) -> bool: return r.has_point(p)):
			continue
		if props.any(func(c: Array) -> bool: return _in_box(c, p)):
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
		var cell := _cell(p)
		var near: PackedVector2Array = grid.get(cell, PackedVector2Array())
		near.append(p)
		grid[cell] = near
	if out.size() < tree_count:
		push_warning("TreeSpawner: placed %d of %d trees" % [out.size(), tree_count])
	return out


## [to_prop_local, half_size] per prop in [constant CLEARING_GROUP].
func _prop_clearings() -> Array[Array]:
	var out: Array[Array] = []
	if not is_inside_tree():
		return out
	for node in get_tree().get_nodes_in_group(CLEARING_GROUP):
		var prop := node as Node3D
		if prop == null or not prop.has_meta(&"clearing_size"):
			continue
		var size: Vector2 = prop.get_meta(&"clearing_size")
		var to_prop := prop.global_transform.affine_inverse() * global_transform
		out.append([to_prop, size / 2.0 + Vector2.ONE * min_tree_spacing / 2.0])
	return out


func _in_box(clearing: Array, p: Vector2) -> bool:
	var to_prop: Transform3D = clearing[0]
	var half: Vector2 = clearing[1]
	var q := to_prop * Vector3(p.x, 0.0, p.y)
	return absf(q.x) <= half.x and absf(q.z) <= half.y


func _crowded(grid: Dictionary[Vector2i, PackedVector2Array], p: Vector2) -> bool:
	var c := _cell(p)
	for x in range(c.x - 1, c.x + 2):
		for y in range(c.y - 1, c.y + 2):
			var near: PackedVector2Array = grid.get(Vector2i(x, y), PackedVector2Array())
			for q in near:
				if p.distance_to(q) < min_tree_spacing:
					return true
	return false


func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / min_tree_spacing).floor())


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
	var tiles: Dictionary[Vector2i, Array] = {}
	for i in transforms.size():
		var o := transforms[i].origin
		var key := Vector2i(floori(o.x / tile_size), floori(o.z / tile_size))
		(tiles.get_or_add(key, []) as Array).append(i)
	var levels: Array[Array] = [
		[tree_meshes_lod0, 0.0, lod0_distance, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
		[
			tree_meshes_lod1,
			lod0_distance,
			lod1_distance,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		],
		[
			tree_meshes_lod2,
			lod1_distance,
			lod2_distance,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		],
		# Full detail in shadow passes cost more than drawing the trees: low detail casts them.
		[
			tree_meshes_shadow,
			near_shadow_distance,
			shadow_distance,
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		],
	]
	if near_shadow_distance > 0.0 and not tree_meshes_shadow.is_empty():
		levels.append(
			[
				tree_meshes_lod1,
				0.0,
				near_shadow_distance,
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			]
		)
	for key: Vector2i in tiles:
		var tile := Node3D.new()
		tile.name = "Tile%d_%d" % [key.x, key.y]
		_add(tile, self)
		var mine: Array = tiles[key]
		for lod in levels.size():
			var meshes: Array[Mesh] = levels[lod][0]
			for m in meshes.size():
				var picked: Array[Transform3D] = []
				for i: int in mine:
					if i % meshes.size() == m:
						picked.append(transforms[i])
				if picked.is_empty():
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = meshes[m]
				mm.instance_count = picked.size()
				for i in picked.size():
					mm.set_instance_transform(i, picked[i])
				var mmi := MultiMeshInstance3D.new()
				mmi.name = (
					["LOD0_%d", "LOD1_%d", "LOD2_%d", "Shadow_%d", "NearShadow_%d"][lod] % (m + 1)
				)
				mmi.multimesh = mm
				mmi.visibility_range_begin = levels[lod][1]
				mmi.visibility_range_end = levels[lod][2]
				mmi.visibility_range_begin_margin = lod_fade_margin
				mmi.visibility_range_end_margin = lod_fade_margin
				mmi.cast_shadow = levels[lod][3]
				_add(mmi, tile)


func _add(node: Node, parent: Node) -> void:
	parent.add_child(node)
