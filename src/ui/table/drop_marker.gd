class_name DropMarker
extends Decal
## Where a carried prop will land: its footprint (its collision shapes as it is turned now) as a
## soft shadow on whatever lies straight below it, the table, the map or another prop. A prop
## with a [member TableProp.footprint] (holes, rounded corners) casts that shape instead.

## How far below the prop the shadow reaches.
const REACH_M := 0.6
## Margin round the footprint, in metres.
const MARGIN_M := 0.002

var _soft := _soft_rect()


func _init() -> void:
	texture_albedo = _soft
	modulate = Color(0.0, 0.0, 0.0, 0.55)
	upper_fade = 0.0
	lower_fade = 0.0
	visible = false


## Show where [param prop] would land, or nothing for null.
func track(prop: TableProp) -> void:
	var corners := _corners(prop) if prop else PackedVector3Array()
	if corners.is_empty():
		visible = false
		return
	var x := prop.global_basis.x
	if Vector2(x.x, x.z).length() < 0.2:  # standing on end: turn with its other side
		x = prop.global_basis.z
	var frame := Basis(Vector3.UP, atan2(-x.z, x.x))
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for c in corners:
		var q := frame.inverse() * c
		lo = lo.min(q)
		hi = hi.max(q)
	var centre := frame * Vector3((lo.x + hi.x) / 2.0, 0.0, (lo.z + hi.z) / 2.0)
	centre.y = lo.y - MARGIN_M - REACH_M / 2.0  # the box ends just under the prop
	global_transform = Transform3D(frame, centre)
	size = Vector3(hi.x - lo.x + 2.0 * MARGIN_M, REACH_M, hi.z - lo.z + 2.0 * MARGIN_M)
	texture_albedo = prop.footprint if prop.footprint else _soft
	visible = true


## The corners of [param prop]'s collision shapes (boxes, cylinders), in world space.
static func _corners(prop: TableProp) -> PackedVector3Array:
	var out := PackedVector3Array()
	for child in prop.get_children():
		var shape := child as CollisionShape3D
		if shape == null or shape.shape == null:
			continue
		var half := Vector3.ZERO
		if shape.shape is BoxShape3D:
			half = (shape.shape as BoxShape3D).size / 2.0
		elif shape.shape is CylinderShape3D:
			var cyl := shape.shape as CylinderShape3D
			half = Vector3(cyl.radius, cyl.height / 2.0, cyl.radius)
		else:
			continue
		for i in 8:
			var sign := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
			out.append(shape.global_transform * (half * sign))
	return out


## A rectangle with soft rounded edges.
static func _soft_rect() -> ImageTexture:
	var px := 64
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	for y in px:
		for x in px:
			var uv := (Vector2(x, y) + Vector2(0.5, 0.5)) / px * 2.0 - Vector2.ONE
			var out_of := Vector2(maxf(absf(uv.x) - 0.82, 0.0), maxf(absf(uv.y) - 0.82, 0.0))
			var a := 1.0 - smoothstep(0.0, 1.0, out_of.length() / 0.18)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)
