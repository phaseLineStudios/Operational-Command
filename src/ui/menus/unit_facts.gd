class_name UnitFacts
extends RefCounted
## What unit selection says about a unit: its vehicles and their condition, its teams, and its
## main weapons with real figures, so units are compared by what they carry.

## Weapons listed, strongest against armour first.
const MAX_WEAPONS := 4


## "4 M60A3 (armour 250/70 mm): 3 working, 1 damaged" per vehicle type, then the teams.
static func vehicles(t: UnitData, s: UnitState) -> String:
	var lines := PackedStringArray()
	var i := 0
	for uv in t.vehicles:
		var v := t.vehicle_type(uv.vehicle_id)
		if v == null:
			continue
		var line := "%d %s" % [uv.count, v.title]
		if v.front_ke_mm > 0.0:
			line += " (armour %.0f/%.0f mm)" % [v.front_ke_mm, v.side_ke_mm]
		var states := s.vehicles.slice(i, i + uv.count)
		i += uv.count
		if not states.is_empty():
			var damaged := states.count(UnitState.IMMOBILISED) + states.count(UnitState.WEAPONS_OUT)
			var lost := states.count(UnitState.DESTROYED)
			line += ": %d working" % (uv.count - damaged - lost)
			if damaged > 0:
				line += ", %d damaged" % damaged
			if lost > 0:
				line += ", %d lost" % lost
		lines.append(line)
	if not t.teams.is_empty():
		var men := 0
		for team in t.teams:
			men += team.men
		lines.append("%d teams, %d men" % [t.teams.size(), men])
	return "\n".join(lines)


## "4 M68 105 mm: 3000 m, pierces 380 mm" for its strongest weapons, then "and N more".
static func weapons(t: UnitData) -> String:
	var counts: Dictionary[String, int] = {}
	for uv in t.vehicles:
		var v := t.vehicle_type(uv.vehicle_id)
		if v:
			for m in v.weapons:
				counts[m.weapon_id] = counts.get(m.weapon_id, 0) + m.count * uv.count
	for team in t.teams:
		for m in team.weapons:
			counts[m.weapon_id] = counts.get(m.weapon_id, 0) + m.count
	var listed: Array[WeaponData] = []
	for id in counts:
		var w := t.weapon_type(id)
		if w:
			listed.append(w)
	listed.sort_custom(
		func(a: WeaponData, b: WeaponData) -> bool:
			if a.penetration_mm != b.penetration_mm:
				return a.penetration_mm > b.penetration_mm
			return a.max_range_m > b.max_range_m
	)
	var lines := PackedStringArray()
	for w: WeaponData in listed.slice(0, MAX_WEAPONS):
		var line := "%d %s: %.0f m" % [counts[w.id], w.title, w.max_range_m]
		if w.penetration_mm > 0.0:
			line += ", pierces %.0f mm" % w.penetration_mm
		lines.append(line)
	if listed.size() > MAX_WEAPONS:
		lines.append("and %d more" % (listed.size() - MAX_WEAPONS))
	return "\n".join(lines)
