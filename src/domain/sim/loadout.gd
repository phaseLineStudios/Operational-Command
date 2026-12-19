class_name Loadout
extends RefCounted
## How a unit's soldiers and rounds are spread over its vehicles, teams and stores in a mission:
## building them from the template, counting them and taking from or adding to them.


## Give [param u] its template's vehicles and teams, full, each team seated in the first
## vehicle of its type with room. Men and rounds the template counts but no vehicle or team
## holds (a unit made in code, an old file) become a team on foot and stores.
static func build(u: SimUnit) -> void:
	var t := u.template
	u.vehicles.clear()
	u.teams.clear()
	u.stores.clear()
	for uv in t.vehicles:
		var data := t.vehicle_type(uv.vehicle_id)
		if data:
			for i in uv.count:
				u.vehicles.append(SimVehicle.new(data, _weapons(t, data.weapons)))
	for ut in t.teams:
		var team := SimTeam.new(ut.title, ut.men, _weapons(t, ut.weapons), ut.rides)
		team.vehicle = _seat(u, team)
		u.teams.append(team)
	var extra := t.strength - men(u)
	if extra > 0:
		u.teams.append(SimTeam.new("Soldiers", extra, []))
	var held := rounds(u)
	for type: Ammo.Type in t.ammo_caps:
		var rest: int = t.ammo_caps[type] - held.get(type, 0)
		if rest > 0:
			u.stores[type] = rest


## Soldiers in [param u]: crews and teams.
static func men(u: SimUnit) -> int:
	var n := 0
	for v in u.vehicles:
		n += v.crew
	for team in u.teams:
		n += team.men
	return n


## Rounds [param u] has per type: in its vehicles, with its teams and in its stores.
static func rounds(u: SimUnit) -> Dictionary[Ammo.Type, int]:
	var out: Dictionary[Ammo.Type, int] = u.stores.duplicate()
	for w in _all_weapons(u):
		out[w.data.ammo] = out.get(w.data.ammo, 0) + w.rounds
	return out


## Add [param delta] rounds of [param type] (negative: take them): weapons first, each up to
## what it holds when full, the rest in the stores. Returns the rounds actually moved.
static func change_rounds(u: SimUnit, type: Ammo.Type, delta: int) -> int:
	var left := absi(delta)
	for w in _all_weapons(u):
		if left == 0:
			break
		if w.data.ammo != type:
			continue
		var n := mini(left, w.capacity - w.rounds if delta > 0 else w.rounds)
		w.rounds += n if delta > 0 else -n
		left -= n
	var store: int = u.stores.get(type, 0)
	var moved := left if delta > 0 else mini(left, store)
	if moved > 0:
		u.stores[type] = store + (moved if delta > 0 else -moved)
	return absi(delta) - left + moved


## Lose [param n] soldiers: teams first (the last listed first), then crews.
static func lose_men(u: SimUnit, n: int) -> void:
	for i in range(u.teams.size() - 1, -1, -1):
		var take := mini(n, u.teams[i].men)
		u.teams[i].men -= take
		n -= take
	for i in range(u.vehicles.size() - 1, -1, -1):
		var take := mini(n, u.vehicles[i].crew)
		u.vehicles[i].crew -= take
		n -= take


## Set the soldiers to [param n]: losing men, or adding them to the first team.
static func set_men(u: SimUnit, n: int) -> void:
	var have := men(u)
	if n < have:
		lose_men(u, have - n)
	elif n > have:
		if u.teams.is_empty():
			u.teams.append(SimTeam.new("Soldiers", 0, []))
		u.teams[0].men += n - have


## A team of [param u] on foot with men left, picked with odds by its size; null if none.
static func team_on_foot(u: SimUnit, rng: RandomNumberGenerator) -> SimTeam:
	var total := 0
	for t in u.teams:
		if t.vehicle == null:
			total += t.men
	if total <= 0:
		return null
	var pick := rng.randi_range(1, total)
	for t in u.teams:
		if t.vehicle == null:
			pick -= t.men
			if pick <= 0:
				return t
	return null


## Leave immobilised vehicles of [param u] behind as it moves off: their crews and riders go on
## foot; the vehicles stay for recovery after the mission.
static func leave_immobilised(u: SimUnit) -> void:
	for v in u.vehicles:
		if v.state == SimVehicle.State.IMMOBILISED:
			bail_out(u, v)


## Everyone in [param v] of [param u] gets out on foot: riders as they are, the crew as a team
## of its own.
static func bail_out(u: SimUnit, v: SimVehicle) -> void:
	for t in riders(u, v):
		t.vehicle = null
	if v.crew > 0:
		u.teams.append(SimTeam.new("Crew of %s" % v.data.title, v.crew, [], v.data.id))
		v.crew = 0


## Teams of [param u] get out of their vehicles. True if any did.
static func dismount(u: SimUnit) -> bool:
	var any := false
	for t in u.teams:
		if t.vehicle:
			t.vehicle = null
			any = true
	return any


## Teams of [param u] on foot that ride get into a vehicle that can drive with room for them:
## their own type first. True if any did; teams with no room stay on foot.
static func mount(u: SimUnit) -> bool:
	var any := false
	for t in u.teams:
		if t.vehicle == null and t.men > 0 and t.rides != "":
			t.vehicle = _seat(u, t)
			any = any or t.vehicle != null
	return any


## Some team of [param u] is on foot that could get into a vehicle with room.
static func can_mount(u: SimUnit) -> bool:
	for t in u.teams:
		if t.vehicle == null and t.men > 0 and t.rides != "" and _seat(u, t) != null:
			return true
	return false


## Some team of [param u] with men left is on foot.
static func any_on_foot(u: SimUnit) -> bool:
	for t in u.teams:
		if t.vehicle == null and t.men > 0:
			return true
	return false


## Some team of [param u] rides in a vehicle.
static func any_mounted(u: SimUnit) -> bool:
	for t in u.teams:
		if t.vehicle:
			return true
	return false


## [param v] can drive: not immobilised or destroyed, and someone to drive it.
static func drives(v: SimVehicle) -> bool:
	return (
		v.crew > 0
		and (v.state == SimVehicle.State.WORKING or v.state == SimVehicle.State.WEAPONS_OUT)
	)


## Teams riding in [param v].
static func riders(u: SimUnit, v: SimVehicle) -> Array[SimTeam]:
	return u.teams.filter(func(t: SimTeam) -> bool: return t.vehicle == v)


static func _weapons(t: UnitData, mounts: Array[WeaponMount]) -> Array[SimWeapon]:
	var out: Array[SimWeapon] = []
	for m in mounts:
		var data := t.weapon_type(m.weapon_id)
		if data:
			out.append(SimWeapon.new(data, m.count, m.rounds))
	return out


# A vehicle that can drive with room for [param t]: its own type first, then any; null if none.
static func _seat(u: SimUnit, t: SimTeam) -> SimVehicle:
	if t.rides == "":
		return null
	var other: SimVehicle = null
	for v in u.vehicles:
		if not drives(v) or (other and v.data.id != t.rides):
			continue
		var taken := 0
		for r in u.teams:
			if r.vehicle == v:
				taken += r.men
		if v.data.seats - taken >= t.men:
			if v.data.id == t.rides:
				return v
			other = v
	return other


static func _all_weapons(u: SimUnit) -> Array[SimWeapon]:
	var out: Array[SimWeapon] = []
	for v in u.vehicles:
		out.append_array(v.weapons)
	for team in u.teams:
		out.append_array(team.weapons)
	return out
