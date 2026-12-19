class_name Sights
extends RefCounted
## How a unit looks out and how it shows, from what it has left: each manned vehicle's sights,
## night sight and height, its soldiers' eyes, and its engines' noise. A vehicle left without
## a crew or destroyed sees nothing and shows nothing (it is a wreck or was left behind).
## The light levels, signature and hearing below are estimates: the measured figures are in
## US Army test reports (DTIC ADA051650 on the tank thermal sight, ADA205591) not read yet.
## What was found: a first-generation intensifier showed a tank at about 600 m by starlight;
## the M60A3's thermal sight was rated past the gun's range; FM 21-75 says sound carries
## further at night and in wet weather. Swap in measured figures when the reports are read.

## Light an image intensifier sees by at night: starlight gives about half its day range.
const INTENSIFIER_LIGHT := 0.5
## Light a thermal sight sees by at night: nearly its day range (its picture is coarser).
const THERMAL_LIGHT := 0.9
## How much further than soldiers a vehicle of [constant STANDARD_HEIGHT_M] is seen.
const VEHICLE_SIGNATURE := 1.2
## Height of a typical armoured vehicle, metres.
const STANDARD_HEIGHT_M := 2.5
## How far a moving vehicle is heard, metres, per [enum VehicleData.EngineNoise]: estimates
## (a tank's tracks carry about 1.5 km).
const HEARD_M: Array[float] = [500.0, 1000.0, 1500.0]
## Share of its hearing a unit keeps while its own vehicles drive.
const HEARING_WHILE_DRIVING := 0.3
## Hearing lost in the heaviest rain.
const RAIN_HEARING_PENALTY := 0.5


## How far [param u] sees by [param light] (0 dark to 1 day), metres, by its best sight:
## each manned vehicle's sights (night sights make up for the dark) and its soldiers' eyes.
## With [param thermal_only], by thermal sights alone (they see through smoke).
static func reach_m(u: SimUnit, light: float, thermal_only := false) -> float:
	var best := 0.0
	for v in u.vehicles:
		if not manned(v):
			continue
		var sight := v.data.night_sight
		if thermal_only and sight != VehicleData.NightSight.THERMAL:
			continue
		best = maxf(best, v.data.spot_m * maxf(light, night_light(sight)))
	if thermal_only:
		return best
	var eyes := u.template.foot_spot_m
	if u.vehicles.is_empty():  # a unit on foot only: its template says how far it sees
		eyes = u.template.spot_m if u.template.spot_m > 0.0 else LineOfSight.DEFAULT_SPOT_M
	for t in u.teams:  # crews look out through their vehicles' sights, the teams by eye
		if t.men > 0:
			return maxf(best, eyes * light)
	return best


## Light [param sight] sees by in full darkness.
static func night_light(sight: VehicleData.NightSight) -> float:
	match sight:
		VehicleData.NightSight.THERMAL:
			return THERMAL_LIGHT
		VehicleData.NightSight.INTENSIFIER:
			return INTENSIFIER_LIGHT
	return 0.0


## Some manned vehicle of [param u] has a thermal sight.
static func has_thermal(u: SimUnit) -> bool:
	for v in u.vehicles:
		if manned(v) and v.data.night_sight == VehicleData.NightSight.THERMAL:
			return true
	return false


## Height [param u] looks from or shows to, metres: its tallest manned vehicle, else
## [param on_foot] (soldiers' eye or body height).
static func height_m(u: SimUnit, on_foot: float) -> float:
	var h := 0.0
	for v in u.vehicles:
		if manned(v):
			h = maxf(h, v.data.height_m)
	return h if h > 0.0 else on_foot


## How much further than soldiers [param u] is seen: its tallest manned vehicle's size.
static func signature(u: SimUnit) -> float:
	var h := height_m(u, 0.0)
	return VEHICLE_SIGNATURE * sqrt(h / STANDARD_HEIGHT_M) if h > 0.0 else 1.0


## How far away [param observer] hears [param target], metres: 0 unless the target's vehicles
## drive; its loudest driving vehicle's noise, less while the observer's own drive and in rain.
static func heard_m(observer: SimUnit, target: SimUnit, rain: float) -> float:
	var v := loudest(target)
	if v == null or not target.is_moving():
		return 0.0
	var m := HEARD_M[v.data.noise]
	if observer.is_moving() and height_m(observer, 0.0) > 0.0:
		m *= HEARING_WHILE_DRIVING
	return m * (1.0 - RAIN_HEARING_PENALTY * clampf(rain / 50.0, 0.0, 1.0))


## The loudest vehicle of [param u] that can drive (tracks before wheels on a tie); null if none.
static func loudest(u: SimUnit) -> SimVehicle:
	var best: SimVehicle = null
	for v in u.vehicles:
		if not Loadout.drives(v):
			continue
		if (
			best == null
			or v.data.noise > best.data.noise
			or (v.data.noise == best.data.noise and v.data.mobility == Mobility.Profile.TRACKED)
		):
			best = v
	return best


## [param v] has a crew and is not destroyed: it looks out and can be seen with its unit.
static func manned(v: SimVehicle) -> bool:
	return v.crew > 0 and v.state != SimVehicle.State.DESTROYED
