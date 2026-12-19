extends RefCounted
## Shared test world: a flat 2000 x 2000 m map with a river (x 900-1100) crossed by one bridge
## at y 1000, a wood (x 200-400, y 200-400), and a few unit types.

var brushes: Dictionary[String, TerrainBrush] = {
	"water": _brush(TerrainBrush.FeatureType.AREA, 0.0, 0),
	"woods": _brush(TerrainBrush.FeatureType.AREA, 2.0, 1, 0.0, 0.05, 0.6, 0.5),
	"bridge": _brush(TerrainBrush.FeatureType.LINEAR, 1.0, 3, 40.0),
	"road": _brush(TerrainBrush.FeatureType.LINEAR, 0.5, 2, 30.0),
}


## A fresh world on the test map with a fixed seed; noon, clear weather, running.
func world(seed: int = 1) -> SimWorld:
	var t := TerrainData.new()
	t.width_m = 2000
	t.height_m = 2000
	t.fit_elevation()
	t.surfaces.append(_area("water", Rect2(900, 0, 200, 2000)))
	t.surfaces.append(_area("woods", Rect2(200, 200, 200, 200)))
	var bridge := TerrainLine.new()
	bridge.brush_id = "bridge"
	bridge.points = PackedVector2Array([Vector2(850, 1000), Vector2(1150, 1000)])
	t.lines.append(bridge)
	var effects: TerrainEffectsConfig = load("res://assets/configs/terrain_effects.tres")
	var ammo: AmmoDamageTable = load("res://assets/configs/ammo_damage.tres")
	var w := SimWorld.new(t, brushes, effects, ammo, seed)
	w.start()
	return w


## Add a unit of [param template] at [param pos].
func add(
	w: SimWorld, template: UnitData, pos: Vector2, side: Stance.Side = Stance.Side.FRIEND
) -> SimUnit:
	var p := PlacedUnit.new()
	p.id = "%s_%d" % [template.id, w.units.size()]
	p.callsign = p.id.to_upper()
	p.position_m = pos
	p.side = side
	var u := SimUnit.create(p, template)
	w.add_unit(u)
	return u


## Run [param seconds] of mission time.
static func run(w: SimWorld, seconds: float) -> void:
	for i in roundi(seconds / SimWorld.TICK_S):
		w.step()


## 36 soldiers on foot in four squads, each with 8 M16A1 and an M60.
static func infantry() -> UnitData:
	var u := UnitData.new()
	u.id = "inf"
	for i in 4:
		var t := UnitTeam.new()
		t.title = "Squad %d" % (i + 1)
		t.men = 9
		t.weapons.append(WeaponMount.new("m16a1", 8, 800))
		t.weapons.append(WeaponMount.new("m60_mg", 1, 500))
		u.teams.append(t)
	return _library(u, 18.0)


## Four M60A3.
static func tanks() -> UnitData:
	var u := UnitData.new()
	u.id = "tank"
	u.vehicles.append(UnitVehicle.new("m60a3", 4))
	return _library(u, 40.0)


## [param vehicle_id] vehicles of the library carrying [param team] (on foot when it has none).
static func carrier(vehicle_id: String, count: int, team: UnitTeam = null) -> UnitData:
	var u := UnitData.new()
	u.id = vehicle_id
	u.vehicles.append(UnitVehicle.new(vehicle_id, count))
	if team:
		u.teams.append(team)
	return _library(u, 40.0)


static func _library(u: UnitData, speed_kph: float) -> UnitData:
	u.resolve(Content.library())
	assert(u.problems.is_empty(), str(u.problems))
	u.speed_kph = speed_kph
	u.spot_m = 1500.0
	return u


static func mortar() -> UnitData:
	var u := _unit("mortar", Mobility.Profile.TRACKED, 12)
	u.ammo_caps = {Ammo.Type.MORTAR_AP: 30, Ammo.Type.MORTAR_SMOKE: 5, Ammo.Type.MORTAR_ILLUM: 3}
	return u


static func engineers() -> UnitData:
	var u := _unit("engr", Mobility.Profile.FOOT, 30)
	u.is_engineer = true
	u.ammo_caps = {
		Ammo.Type.ENGINEER_MINE: 2, Ammo.Type.ENGINEER_DEMO: 2, Ammo.Type.ENGINEER_BRIDGE: 2
	}
	return u


static func supply() -> UnitData:
	var u := _unit("supply", Mobility.Profile.WHEELED, 20)
	u.throughput = {"equipment": 500.0, "fuel": 500.0}
	u.supply_transfer_rate = 10.0
	u.supply_transfer_radius_m = 30.0
	return u


static func _unit(id: String, mobility: Mobility.Profile, strength: int) -> UnitData:
	var u := UnitData.new()
	u.id = id
	u.mobility = mobility
	u.strength = strength
	u.spot_m = 1500.0
	u.range_m = 800.0
	u.speed_kph = 18.0
	return u


static func _area(brush: String, r: Rect2) -> TerrainSurface:
	var s := TerrainSurface.new()
	s.brush_id = brush
	s.points = PackedVector2Array(
		[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	)
	return s


static func _brush(
	type: TerrainBrush.FeatureType,
	move: float,
	z: int,
	bridge_tons: float = 0.0,
	atten: float = 0.0,
	conceal: float = 0.0,
	cover: float = 0.0
) -> TerrainBrush:
	var b := TerrainBrush.new()
	b.feature_type = type
	b.mv_foot = move
	b.mv_tracked = move
	b.mv_wheeled = move
	b.mv_riverine = move
	b.z_index = z
	b.bridge_capacity_tons = bridge_tons
	b.los_attenuation_per_m = atten
	b.concealment = conceal
	b.cover_reduction = cover
	return b
