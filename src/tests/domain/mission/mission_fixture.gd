class_name MissionFixture
extends RefCounted
## Builds missions for tests.


## A mission of [param s] on its own map with the default deployment, or null if it has none.
static func mission_for(s: ScenarioData, seed := 7) -> Mission:
	if s.terrain_id.is_empty() or Content.terrain(s.terrain_id) == null:
		return null
	return MissionSetup.build(s, MissionSetup.default_assignments(s), seed)
