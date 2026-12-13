class_name SimZone
extends RefCounted
## A circular battlefield effect: a smoke screen, an illuminated area or a minefield.

enum Kind { SMOKE, ILLUMINATION, MINEFIELD }

var kind: Kind
var centre_m: Vector2
var radius_m: float
## Side that made it (minefields only harm the other side).
var side: Stance.Side
## Mission time it disappears; INF for minefields.
var expires_s: float


func _init(
	p_kind: Kind, centre: Vector2, radius: float, p_side: Stance.Side, expires: float
) -> void:
	kind = p_kind
	centre_m = centre
	radius_m = radius
	side = p_side
	expires_s = expires


func contains(p_m: Vector2) -> bool:
	return p_m.distance_to(centre_m) <= radius_m


## The segment [param a]–[param b] passes through the zone.
func crosses(a: Vector2, b: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(centre_m, a, b).distance_to(centre_m) <= radius_m
