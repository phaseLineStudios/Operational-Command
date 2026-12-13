class_name LineOfSight
extends RefCounted
## What can see what on the mission map: ground in the way, woods, smoke, darkness and weather.

## Woods attenuation at or above which a target is hidden (the old game's threshold).
const ATTEN_BLOCKS := 3.4
## Most height samples along one sight line.
const MAX_SAMPLES := 256
## Spotting range for templates that have none.
const DEFAULT_SPOT_M := 2000.0
## Spotting range bonus of a unit on recon.
const RECON_SPOT_BONUS := 1.25
## Spotting range lost in the heaviest rain.
const RAIN_SPOT_PENALTY := 0.3

# Weak: the world owns this object, and a strong link back would keep both alive forever.
var _world_ref: WeakRef
var _world: SimWorld:
	get:
		return _world_ref.get_ref() as SimWorld


func _init(world: SimWorld) -> void:
	_world_ref = weakref(world)


## Woods attenuation along [param a]–[param b]; INF when the ground or smoke blocks it.
func trace(a: Vector2, b: Vector2) -> float:
	for z in _world.zones_of(SimZone.Kind.SMOKE):
		if z.crosses(a, b):
			return INF
	var cfg := _world.effects
	var terrain := _world.terrain
	var dist := a.distance_to(b)
	if dist < 0.001:
		return 0.0
	var steps := clampi(ceili(dist / maxf(cfg.los_raycast_step_m, 1.0)), 1, MAX_SAMPLES)
	var h_a := terrain.elevation_m_at(a) + cfg.los_attacker_eye_h_m
	var h_b := terrain.elevation_m_at(b) + cfg.los_target_h_m
	var step_len := dist / steps
	var atten := 0.0
	for i in range(1, steps):
		var t := float(i) / steps
		var p := a.lerp(b, t)
		if terrain.elevation_m_at(p) > lerpf(h_a, h_b, t):
			return INF
		var brush := terrain.area_brush_at(p)
		if brush:
			atten += brush.los_attenuation_per_m * step_len
	return atten


## [param observer] can see [param target] now.
func can_see(observer: SimUnit, target: SimUnit) -> bool:
	var range_m := observer.position_m.distance_to(target.position_m)
	if range_m > spot_range_m(observer, target, range_m):
		return false
	return trace(observer.position_m, target.position_m) < ATTEN_BLOCKS


## How far [param observer] could see [param target] at [param range_m], given the target's
## cover and behaviour, the light at the target and the weather.
func spot_range_m(observer: SimUnit, target: SimUnit, range_m: float) -> float:
	var reach := observer.template.spot_m if observer.template.spot_m > 0.0 else DEFAULT_SPOT_M
	reach *= concealment_factor(target.position_m, range_m)
	reach *= behaviour_visibility(target.behaviour)
	if observer.posture == SimUnit.Posture.RECON:
		reach *= RECON_SPOT_BONUS
	reach *= _world.light_at(target.position_m)
	reach *= 1.0 - RAIN_SPOT_PENALTY * clampf(_world.weather.rain / 50.0, 0.0, 1.0)
	return minf(reach, _world.weather.fog_m)


## 1 in the open, lower in concealing terrain; concealment counts fully from
## [member TerrainEffectsConfig.conceal_full_effect_range_m] away.
func concealment_factor(p_m: Vector2, range_m: float) -> float:
	var brush := _world.terrain.area_brush_at(p_m)
	if brush == null:
		return 1.0
	var cfg := _world.effects
	var scale := clampf(range_m / maxf(cfg.conceal_full_effect_range_m, 1.0), 0.0, 1.0)
	return 1.0 - clampf(brush.concealment, 0.0, 1.0) * scale


## Fog and rain as one 0–1 figure (fog under 8 km or rain up to 50 mm/h), as before.
func weather_severity() -> float:
	var fog := clampf(1.0 - _world.weather.fog_m / 8000.0, 0.0, 1.0)
	var rain := clampf(_world.weather.rain / 50.0, 0.0, 1.0)
	return maxf(fog, rain)


## How much easier (above 1) or harder a unit is to spot when acting this way.
static func behaviour_visibility(b: Stance.Behaviour) -> float:
	match b:
		Stance.Behaviour.CARELESS:
			return 1.1
		Stance.Behaviour.AWARE:
			return 0.9
		Stance.Behaviour.COMBAT:
			return 0.8
		Stance.Behaviour.STEALTH:
			return 0.6
	return 1.0
