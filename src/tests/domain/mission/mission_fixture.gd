class_name MissionFixture
extends RefCounted
## Builds missions for tests.


## A mission of [param s] on its own map, or null if it has none.
static func mission_for(s: ScenarioData, seed := 7) -> Mission:
	if s.terrain_id.is_empty() or Content.terrain(s.terrain_id) == null:
		return null
	var w := SimWorld.new(
		Content.terrain(s.terrain_id),
		Content.all_brushes(),
		Content.terrain_effects(),
		Content.ammo_damage(),
		seed
	)
	var templates: Dictionary[String, UnitData] = {}
	for p in s.units:
		var t := Content.unit(p.unit_id)
		if t:
			templates[p.unit_id] = t
	w.load_scenario(s, templates)
	MissionFixture.deploy(w, s)
	return Mission.new(w, s, Content.voice_lines(), seed)


## Fill every deployment slot with the first recruitable unit whose role it allows, as the
## player's.
static func deploy(w: SimWorld, s: ScenarioData) -> void:
	for slot in s.deployment.slots:
		for id in s.deployment.recruit_ids:
			var t := Content.unit(id)
			if t == null or t.role not in slot.allowed_roles:
				continue
			var p := PlacedUnit.new()
			p.id = slot.key
			p.unit_id = id
			p.callsign = slot.callsign
			p.position_m = slot.start_position_m
			p.playable = true
			w.add_unit(SimUnit.create(p, t))
			break
