class_name MissionSetup
extends RefCounted
## Builds a [Mission] from content: the scenario's map and units, plus the player's units in the
## deployment slots.


## A mission of [param s] with [param assignments] (slot key -> unit id) deployed as the
## player's units, starting from [param states] (by unit id; fresh when missing); null if the
## scenario has no map. [param seed] 0 is random.
static func build(
	s: ScenarioData,
	assignments: Dictionary[String, String],
	seed := 0,
	states: Dictionary[String, UnitState] = {}
) -> Mission:
	var terrain := Content.terrain(s.terrain_id)
	if terrain == null:
		Log.error("mission", "scenario '%s' has no map '%s'" % [s.id, s.terrain_id])
		return null
	var w := SimWorld.new(
		terrain, Content.all_brushes(), Content.terrain_effects(), Content.ammo_damage(), seed
	)
	var templates: Dictionary[String, UnitData] = {}
	for p in s.units:
		var t := Content.unit(p.unit_id)
		if t:
			templates[p.unit_id] = t
	w.load_scenario(s, templates)
	var held := {}
	for trig in s.triggers:
		for i in trig.synced_slots:
			held[i] = true
	for i in s.deployment.slots.size():
		var slot := s.deployment.slots[i]
		var unit_id: String = assignments.get(slot.key, "")
		if unit_id == "":
			continue  # the player left this slot empty
		var t := Content.unit(unit_id)
		if t == null:
			continue
		var p := PlacedUnit.new()
		p.id = slot.key
		p.unit_id = t.id
		p.callsign = slot.callsign
		p.position_m = slot.start_position_m
		p.playable = true
		p.miles = slot.miles
		p.voice = slot.voice
		var state: UnitState = states.get(t.id)
		var u := SimUnit.create(p, t, state)
		if held.has(i):
			w.hold_unit(u)
		else:
			w.add_unit(u)
	return Mission.new(w, s, Content.voice_lines(), seed)


## For each slot, the first recruitable unit its roles allow that no earlier slot took (a stand-in
## for the player's pick).
static func default_assignments(s: ScenarioData) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for slot in s.deployment.slots:
		for id in s.deployment.recruit_ids:
			var t := Content.unit(id)
			if t and t.role in slot.allowed_roles and not id in out.values():
				out[slot.key] = id
				break
	return out


## Build the path grids [param world]'s units plan on now (loading) rather than on the first
## orders and commander plans of the mission.
static func warm_paths(world: SimWorld) -> void:
	for u in world.units:
		for route: PathGrid.Route in [PathGrid.Route.ROADS, PathGrid.Route.SHORTEST]:
			world.paths.grid_for(u, route)
