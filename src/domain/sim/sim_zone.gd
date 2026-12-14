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

var _spotted_by: Dictionary[Stance.Side, bool] = {}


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


## [param s] knows this zone is there: it made it or spotted it (smoke and flares are seen by all).
func known_to(s: Stance.Side) -> bool:
	return kind != Kind.MINEFIELD or s == side or _spotted_by.has(s)


## [param s] found this zone; false if it knew already.
func spot(s: Stance.Side) -> bool:
	if known_to(s):
		return false
	_spotted_by[s] = true
	return true
