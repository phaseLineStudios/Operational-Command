class_name Loadout
extends RefCounted
## How a unit's soldiers and rounds are spread over its vehicles, teams and stores in a mission:
## building them from the template, counting them and taking from or adding to them.

## Men a carrier (a vehicle with seats) takes over its seats, riding on top, when the unit has
## lost carriers; they are as open to fire as men on foot ([member SimTeam.outside]).
const EXTRA_RIDERS := 4


## Give [param u] its template's vehicles and teams, full, each team seated in the first
## vehicle of its type with room. Men and rounds the template counts but no vehicle or team
## holds (a unit made in code, an old file) become a team on foot and stores.
static func build(u: SimUnit) -> void:
	var t := u.template
	u.vehicles.clear()
	u.teams.clear()
	u.stores.clear()
	u.store_caps.clear()
	for uv in t.vehicles:
		var data := t.vehicle_type(uv.vehicle_id)
		if data:
			for i in uv.count:
				u.vehicles.append(SimVehicle.new(data, _weapons(t, data.weapons)))
	for ut in t.teams:
		var team := SimTeam.new(ut.title, ut.men, _weapons(t, ut.weapons), ut.rides)
		_board(u, team)
		u.teams.append(team)
	var extra := t.strength - men(u)
	if extra > 0:
		u.teams.append(SimTeam.new("Soldiers", extra, []))
	var held := rounds(u)
	for type: Ammo.Type in t.ammo_caps:
		var rest: int = t.ammo_caps[type] - held.get(type, 0)
		if rest > 0:
			u.stores[type] = rest
			u.store_caps[type] = rest


## Write [param u]'s vehicles, crews and men into [param s] for the next mission. Men outside
## the template's crews and teams (crews who bailed out, the soldiers of a unit made in code)
## are spare. A vehicle left behind stays as it was: missions are only carried on when won,
## when the side holds the ground and recovers it.
static func save(u: SimUnit, s: UnitState) -> void:
	s.strength = men(u)
	s.vehicles.clear()
	s.crews.clear()
	for v in u.vehicles:
		s.vehicles.append(SimVehicle.State.find_key(v.state))
		s.crews.append(v.crew)
	var listed := u.template.teams.size()
	s.teams.clear()
	s.spare = 0
	for i in u.teams.size():
		if i < listed:
			s.teams.append(u.teams[i].men)
		else:
			s.spare += u.teams[i].men


## Put [param u] (fresh from [method build]) in the condition [param s] saved. Spare men fill
## empty crews of vehicles not destroyed first, then the teams; any left over form a team. An
## old state, or one for a template since changed, only sets the number of men.
static func restore(u: SimUnit, s: UnitState) -> void:
	var t := u.template
	if (
		s.vehicles.size() != u.vehicles.size()
		or s.crews.size() != u.vehicles.size()
		or s.teams.size() != t.teams.size()
	):
		set_men(u, roundi(s.strength))
		return
	var spare := s.spare
	for i in u.vehicles.size():
		var v := u.vehicles[i]
		v.state = maxi(0, SimVehicle.State.keys().find(s.vehicles[i])) as SimVehicle.State
		v.crew = mini(s.crews[i], v.data.crew)
		spare += s.crews[i] - v.crew
	for i in t.teams.size():
		u.teams[i].men = mini(s.teams[i], t.teams[i].men)
		spare += s.teams[i] - u.teams[i].men
	for v in u.vehicles:
		if v.state != SimVehicle.State.DESTROYED:
			var n := mini(spare, v.data.crew - v.crew)
			v.crew += n
			spare -= n
	for i in t.teams.size():
		var n := mini(spare, t.teams[i].men - u.teams[i].men)
		u.teams[i].men += n
		spare -= n
	if spare > 0:
		u.teams.append(SimTeam.new("Soldiers", spare, []))
	for team in u.teams:
		if team.vehicle and not drives(team.vehicle):
			team.vehicle = null
	mount(u)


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


## Rounds [param u] can hold per type now: its manned vehicles' and teams' weapons full, plus
## its stores full.
static func capacity(u: SimUnit) -> Dictionary[Ammo.Type, int]:
	var out: Dictionary[Ammo.Type, int] = u.store_caps.duplicate()
	for w in _all_weapons(u):
		out[w.data.ammo] = out.get(w.data.ammo, 0) + w.capacity
	return out


## Add [param delta] rounds of [param type] (negative: take them): weapons first, each up to
## what it holds when full, the rest in the stores up to theirs. Returns the rounds moved.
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
	var room: int = u.store_caps.get(type, 0) - store
	var moved := mini(left, room) if delta > 0 else mini(left, store)
	if moved > 0:
		u.stores[type] = store + (moved if delta > 0 else -moved)
	return absi(delta) - left + moved


## Lose [param n] soldiers: teams first, one man at a time from the largest so losses spread and
## no team (with its rounds) is wiped out before the others; then crews, the last listed first.
static func lose_men(u: SimUnit, n: int) -> void:
	while n > 0:
		var largest: SimTeam = null
		for t in u.teams:
			if t.men > 0 and (largest == null or t.men > largest.men):
				largest = t
		if largest == null:
			break
		largest.men -= 1
		n -= 1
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


## A team of [param u] out in the open ([method exposed]), picked with odds by its size; null if
## none.
static func team_on_foot(u: SimUnit, rng: RandomNumberGenerator) -> SimTeam:
	var total := 0
	for t in u.teams:
		if exposed(t):
			total += t.men
	if total <= 0:
		return null
	var pick := rng.randi_range(1, total)
	for t in u.teams:
		if exposed(t):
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
		var arms: Array[SimWeapon] = []
		for m in v.data.crew_weapons:  # the survivors' share of the full crew's weapons
			var data := u.template.weapon_type(m.weapon_id)
			var n := ceili(float(m.count) * v.crew / maxi(v.data.crew, 1))
			if data and n > 0:
				arms.append(SimWeapon.new(data, n, m.rounds * n / maxi(m.count, 1)))
		u.teams.append(SimTeam.new("Crew of %s" % v.data.title, v.crew, arms, v.data.id))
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
			_board(u, t)
			any = any or t.vehicle != null
	return any


## [param t] has men out in the open: on foot or riding on top of a vehicle.
static func exposed(t: SimTeam) -> bool:
	return t.men > 0 and (t.vehicle == null or t.outside)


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


# Seat [param t] in a vehicle of [param u] (inside if there is room, else on top) or leave it on
# foot.
static func _board(u: SimUnit, t: SimTeam) -> void:
	t.outside = false
	t.vehicle = _seat_in(u, t, 0) if t.rides != "" else null
	if t.vehicle == null and t.rides != "":
		t.vehicle = _seat_in(u, t, EXTRA_RIDERS)
		t.outside = t.vehicle != null


# A vehicle that can drive with room for [param t]: in the seats first, then squeezed in and on
# top (up to [constant EXTRA_RIDERS] more per carrier). Null if there is no room even so.
static func _seat(u: SimUnit, t: SimTeam) -> SimVehicle:
	if t.rides == "":
		return null
	var v := _seat_in(u, t, 0)
	return v if v else _seat_in(u, t, EXTRA_RIDERS)


# A vehicle with room for [param t] when each carrier takes [param extra] men over its seats: its
# own type first, then any. When none has room for the whole team but the free places together
# do, the men cross-load and the team counts as riding the roomiest vehicle.
static func _seat_in(u: SimUnit, t: SimTeam, extra: int) -> SimVehicle:
	var other: SimVehicle = null
	var roomiest: SimVehicle = null
	var most := 0
	var free := 0
	for v in u.vehicles:
		if not drives(v):
			continue
		var room := v.data.seats + (extra if v.data.seats > 0 else 0)
		for r in u.teams:
			if r.vehicle == v:
				room -= r.men
		if room <= 0:
			continue
		free += room
		if room > most:
			roomiest = v
			most = room
		if room >= t.men:
			if v.data.id == t.rides:
				return v
			if other == null:
				other = v
	if other:
		return other
	return roomiest if free >= t.men else null


# Weapons the unit still has: those of vehicles not destroyed and with a crew (rounds left in a
# wreck or an abandoned vehicle are gone) and of teams with men left.
static func _all_weapons(u: SimUnit) -> Array[SimWeapon]:
	var out: Array[SimWeapon] = []
	for v in u.vehicles:
		if v.crew > 0 and v.state != SimVehicle.State.DESTROYED:
			out.append_array(v.weapons)
	for team in u.teams:
		if team.men > 0:
			out.append_array(team.weapons)
	return out
