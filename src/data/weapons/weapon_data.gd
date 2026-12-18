class_name WeaponData
extends Resource
## A weapon type, e.g. "M68 105 mm gun" or "RPG-7": what one of it does when it fires. Shared by
## every vehicle and team that carries one. Numbers are real-world figures; [member notes] says
## where they come from.

## What kind of hole it makes in armour.
enum Penetrator {
	## No armour-piercing effect worth counting (rifles, HE).
	NONE,
	## Kinetic energy: a hard, fast projectile (APDS, APFSDS, AP bullets); weaker with range.
	KE,
	## Shaped charge (HEAT, missiles, rockets); the same at any range.
	HEAT,
}

## How it is aimed, which sets how its chance to hit falls with range.
enum FireControl {
	## Aimed by a soldier: rifles, machine guns, rocket launchers.
	HAND_HELD,
	## Vehicle sight, no stabiliser or rangefinder (BRDM-2 turret, older guns).
	OPTICAL,
	## Stabilised sight with an optical or stereo rangefinder (Leopard 1, T-62).
	STABILISED,
	## Laser rangefinder and ballistic computer (M60A3, Leopard 1A3/A4).
	COMPUTED,
	## Guided missile (TOW, MILAN, Sagger): steady until maximum range, slow to arrive.
	GUIDED,
}

## Unique id; equals the content file name.
@export var id: String = ""
@export var title: String = ""
## Supply class it fires: the stock it draws on and resupply refills.
@export var ammo: Ammo.Type = Ammo.Type.SMALL_ARMS
@export var penetrator: Penetrator = Penetrator.NONE
## Armour it pierces at 1,000 m, mm of steel; 0 when it pierces none.
@export_range(0, 2000) var penetration_mm: float = 0.0
## Penetration lost per kilometre further away (kinetic rounds); shaped charges lose none.
@export_range(0, 500) var penetration_loss_per_km: float = 0.0
## Radius in which one round kills or wounds people in the open (HE, fragmentation); 0 for
## bullets, where every hit is one casualty at most.
@export_range(0, 100) var lethal_radius_m: float = 0.0
## Range at which it is still used as intended, metres.
@export_range(0, 10000) var effective_range_m: float = 300.0
## Furthest it can reach, metres.
@export_range(0, 30000) var max_range_m: float = 500.0
## Closest it can be used, metres (missiles must arm and gather).
@export_range(0, 1000) var min_range_m: float = 0.0
## Aimed shots, or bursts, per minute in a fight (not the cyclic rate).
@export_range(0, 600) var shots_per_minute: float = 10.0
## Rounds one shot uses: 1 for a shell or missile, a burst for a machine gun.
@export_range(1, 200) var rounds_per_shot: int = 1
@export var fire_control: FireControl = FireControl.HAND_HELD
## Flight speed of a guided missile, metres per second; 0 for anything else.
@export_range(0, 2000) var missile_speed_mps: float = 0.0
## Sources of the numbers, and what is still to check.
@export_multiline var notes: String = ""


## Armour it pierces at [param range_m], mm.
func penetration_at(range_m: float) -> float:
	if penetrator == Penetrator.KE:
		return maxf(0.0, penetration_mm - penetration_loss_per_km * (range_m - 1000.0) / 1000.0)
	return penetration_mm


## Whether it can be fired at [param range_m].
func reaches(range_m: float) -> bool:
	return range_m >= min_range_m and range_m <= max_range_m


## Seconds from one shot to the next.
func cycle_s() -> float:
	return 60.0 / maxf(shots_per_minute, 0.01)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"ammo": Ammo.type_name(ammo),
		"penetrator": Penetrator.find_key(penetrator),
		"penetration_mm": penetration_mm,
		"penetration_loss_per_km": penetration_loss_per_km,
		"lethal_radius_m": lethal_radius_m,
		"effective_range_m": effective_range_m,
		"max_range_m": max_range_m,
		"min_range_m": min_range_m,
		"shots_per_minute": shots_per_minute,
		"rounds_per_shot": rounds_per_shot,
		"fire_control": FireControl.find_key(fire_control),
		"missile_speed_mps": missile_speed_mps,
		"notes": notes,
	}


static func from_dict(r: DictReader) -> WeaponData:
	var w := WeaponData.new()
	w.id = r.string("id")
	w.title = r.string("title")
	var ammo := r.string("ammo", Ammo.type_name(w.ammo))
	w.ammo = Ammo.from_name(ammo)
	if ammo != "" and w.ammo == Ammo.Type.NONE:
		r.issues.append("%s.ammo: unknown ammunition '%s'" % [w.id, ammo])
	w.penetrator = r.enum_index("penetrator", Penetrator.keys(), w.penetrator) as Penetrator
	w.penetration_mm = r.number("penetration_mm")
	w.penetration_loss_per_km = r.number("penetration_loss_per_km")
	w.lethal_radius_m = r.number("lethal_radius_m")
	w.effective_range_m = r.number("effective_range_m", w.effective_range_m)
	w.max_range_m = r.number("max_range_m", w.max_range_m)
	w.min_range_m = r.number("min_range_m")
	w.shots_per_minute = r.number("shots_per_minute", w.shots_per_minute)
	w.rounds_per_shot = r.integer("rounds_per_shot", w.rounds_per_shot)
	w.fire_control = r.enum_index("fire_control", FireControl.keys(), w.fire_control) as FireControl
	w.missile_speed_mps = r.number("missile_speed_mps")
	w.notes = r.string("notes")
	return w


## Schema history of weapon files. v1 is the first.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new("weapon", [func(d: Dictionary) -> Dictionary: return d])
