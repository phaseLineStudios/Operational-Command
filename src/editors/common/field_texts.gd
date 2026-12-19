class_name FieldTexts
extends RefCounted
## What the editors call each field and the hover help that explains it, in plain words. A key
## is a property name, or "Class.property" where a class means something else by it; a field
## missing here shows its property name.

## Key -> [label, help].
const TEXTS: Dictionary[String, Array] = {
	# shared
	"title": ["Title", "The name players see."],
	"description": ["Description", "A few sentences shown where it is picked. BBCode allowed."],
	"preview_path": ["Picture", "Picture shown where it is picked (PNG or JPG)."],
	"order": ["Sort order", "Lower numbers are listed first."],
	"id": ["Id", "Unique name used by scripts and files. Letters, digits and _ only."],
	"side": ["Side", "Friend: the player's side. Enemy: the opponent."],
	"callsign": ["Callsign", "Radio name, e.g. ALPHA. Spoken orders use it."],
	"radius_m": ["Radius (m)", "Size of the area around its centre."],
	"position_m": ["Position (x, y m)", "Where it is on the map. Easier: drag it on the map."],
	"center_m": ["Centre (x, y m)", "Where it is on the map. Easier: drag it on the map."],
	# campaign
	"blurb": ["Teaser", "One line shown in the campaign list."],
	"scenario_bg_path": ["Mission map", "Map picture behind the mission pins on mission select."],
	"CampaignData.order": ["Sort order", "Where the campaign is listed; lower comes first."],
	# scenario
	"difficulty": ["Difficulty", "Shown to the player on mission select."],
	"map_position":
	[
		"Campaign map pin (x, y)",
		(
			"Where the mission's pin sits on the campaign map, 0-1 across and down. Easier: drag "
			+ "the pin in the campaign editor."
		)
	],
	"ScenarioData.order": ["Sort order", "Where the mission is listed outside a campaign."],
	"video_path": ["Intro video", "Video played before the briefing (OGV); none to skip it."],
	"start_time": ["Start", "Date and time the mission starts; sets daylight and season."],
	"unit_points": ["Unit points", "Points the player spends on units at unit selection."],
	"replacement_pool":
	["Replacement soldiers", "Soldiers available to bring damaged units back to strength."],
	"repair_points":
	["Repair points", "Vehicle repairs before the mission: 1 a damaged vehicle, 3 a lost one."],
	"rain": ["Rain", "0 is dry, 10 a shower, 50 a downpour. Falls as snow in winter."],
	"fog_m": ["Visibility (m)", "How far one can see through fog and haze. 8000 is clear."],
	"wind_dir": ["Wind from (°)", "Direction the wind blows from: 0 north, 90 east."],
	"wind_speed_m": ["Wind speed (m/s)", "1 is calm, 10 strong, 20 a gale."],
	# briefing
	"Briefing.title": ["Operation name", "Heading of the briefing, e.g. OPERATION IRON BRIDGE."],
	"enemy": ["Enemy forces", "What is known about the enemy: strength, positions, intent."],
	"friendly": ["Friendly forces", "Who else is around and what they are doing."],
	"attachments":
	["Attachments", "Units attached to the player's force or taken away from it, and when."],
	"terrain": ["Terrain", "The ground: rivers, woods, high ground, roads."],
	"weather": ["Weather", "Weather as the briefing officer tells it."],
	"Briefing.start_time": ["H-hour", "Start time as written in the order, e.g. 0530 local."],
	"mission": ["Mission", "The task in one or two sentences: who, what, where, why."],
	"execution": ["Concept", "The plan in outline: how the mission will be carried out."],
	"tasks": ["Tasks", "What each of the player's units is to do."],
	"coordinating": ["Coordinating", "Timings, boundaries, rules of engagement, reports to send."],
	"admin_logi": ["Admin and logistics", "Ammunition, fuel, medical, prisoners, transport."],
	"command_signal":
	[
		"Command and signal",
		"Where the headquarters is, who takes over, frequencies, call signs, recognition signals."
	],
	"board_texture_path": ["Board picture", "Background of the intel board; none for the default."],
	"success": ["Success when", "What counts as done, as the player reads it."],
	"score": ["Points", "Score awarded when the objective is completed."],
	"IntelItem.kind": ["Shows", "A text document or a picture."],
	"content_path": ["File", "The document text or picture to pin on the board."],
	"board_position": ["Place on board (x, y)", "0-1 across and down the intel board."],
	# placed things
	"combat_mode": ["Fire discipline", "When the unit opens fire."],
	"behaviour": ["Behaviour", "How carefully the unit moves: safe, aware, combat or stealth."],
	"playable": ["Player commands it", "The player gives this unit orders by radio."],
	"control": ["Run by", "Who moves the unit: its scripted tasks, the enemy commander, or both."],
	"miles":
	[
		"MILES (exercise)",
		"Training gear: fires blanks; its hits only put units with MILES out of action.",
	],
	"voice":
	[
		"Radio voice",
		"Voice it speaks in on the radio; empty picks one no other unit has.",
	],
	"stay_put":
	[
		"Stay put",
		(
			"The commander keeps it exactly where it is; off, it may shift to better ground nearby "
			+ "and set ambushes."
		)
	],
	"key": ["Slot key", "Unique name of the slot, e.g. PLT_1."],
	"allowed_roles":
	["Accepts roles", "Unit roles that may fill the slot, comma separated, e.g. INF, ARMOR."],
	"start_position_m": ["Start (x, y m)", "Where the unit starts. Easier: drag it on the map."],
	"shape": ["Shape", "Circle or rectangle."],
	"size_m": ["Size (m)", "Width and height; a circle uses the first number as its diameter."],
	"presence": ["Fires when", "Who must be inside the area, if anyone."],
	"require_duration_s": ["After (s)", "Seconds the condition must hold before it fires."],
	"run_once": ["Only once", "Fire at most once per mission."],
	"condition_expr":
	["Condition", "Script that must return true for the trigger to fire; empty for none."],
	"on_activate_expr": ["When it fires", "Script run when the trigger fires."],
	"on_deactivate_expr": ["When it stops", "Script run when the condition stops holding."],
	"mission_script":
	[
		"Mission script",
		"Shared functions and variables, setup run at load, and event handlers (onUnitDestroyed...)."
	],
	"IntentArea.name": ["Name", "Shown on the editor map, e.g. OBJ BRIDGE."],
	"IntentArea.kind": ["Order", "Hold it, take it, or fall back to it."],
	"posture": ["Posture", "What the commander does overall: defend, attack, delay, screen."],
	"hold_time_s": ["Hold for (s)", "Seconds to hold before the next task; 0 holds for good."],
	"dwell_s": ["Pause (s)", "Seconds to wait at each patrol point."],
	"duration_s": ["Wait (s)", "Seconds to wait before the next task."],
	"keyword": ["Phrase", "What the player says or types, e.g. radio check."],
	"additional_grammar": ["Extra words", "Words of the phrase speech recognition must know."],
	"trigger_id": ["Fires trigger", "Id of the trigger the phrase fires."],
	"route_as_order": ["Also an order", "Also treat the phrase as a normal radio order."],
	# units
	"role": ["Role", "Deployment role, e.g. INF, ARMOR, SUPPORT, HQ. Slots accept roles."],
	"allowed_slots": ["Fits slots", "Slot roles this unit may fill, comma separated."],
	"cost": ["Cost (points)", "Unit points the player pays to field it."],
	"mobility": ["Moves as", "Foot, wheeled, tracked or boat: sets speed on each ground."],
	"UnitData.size": ["Echelon", "Team up to brigade; drawn above the map symbol."],
	"UnitData.kind": ["Type", "Branch shown inside the map symbol."],
	"modifier_1": ["Symbol mark (top)", "Extra mark in the top of the symbol."],
	"modifier_2": ["Symbol mark (bottom)", "Extra mark in the bottom of the symbol."],
	"strength": ["Soldiers", "Personnel at full strength."],
	"is_engineer": ["Engineers", "Can lay and clear mines and build obstacles."],
	"is_medical": ["Medics", "Treats wounded of nearby units."],
	"base_experience": ["Experience", "Experience a new unit starts with: 0 green, 1 veteran."],
	"doctrine": ["Doctrine", "AI profile the computer uses when it commands this unit."],
	"equipment_tags": ["Tags", "Words for scripts and filters, comma separated."],
	"defense": ["Protection", "How well it shrugs off fire; armour scores high."],
	"spot_m": ["Spotting range (m)", "How far it sees in clear weather."],
	"range_m": ["Weapon range (m)", "How far it can fire."],
	"morale": ["Morale", "Starting morale: 0 breaks at once, 1 never wavers."],
	"speed_kph": ["Top speed (km/h)", "Speed on a good road."],
	"understrength_threshold":
	["Understrength below", "Share of soldiers left below which it reports understrength."],
	"ammo_low_threshold": ["Low ammo at", "Share of ammunition left when it reports low."],
	"ammo_critical_threshold": ["Critical ammo at", "Share left when it reports critical."],
	"throughput":
	[
		"Supplies carried",
		(
			"Stock it hands out: fuel (100 = one full tank) and rounds per ammunition type, e.g."
			+ " TANK_GUN=500. Empty for none."
		),
	],
	"supply_transfer_rate":
	["Ammo hand-over (kg/s)", "Kilograms of ammunition it gives per second."],
	"fuel_transfer_rate": ["Refuel speed (%/s)", "Fuel it gives per second, in percent of a tank."],
	"supply_transfer_radius_m": ["Resupply reach (m)", "How close units must be to resupply."],
	"EquipmentItem.name": ["Name", "e.g. M60A3 or AN/PRC-77."],
	"category": ["Group", "Weapon, vehicle, radio or other."],
	"count": ["How many", "Number the unit has."],
	"ammo": ["Fires", "Ammunition it uses; none for vehicles and radios."],
	"EquipmentItem.range_m": ["Range (m)", "How far this weapon reaches; 0 is the unit's range."],
	"burst": ["Rounds per shot", "Rounds one fires per shot; 0 is the usual for its ammunition."],
	# equipment library
	"notes": ["Sources", "Where the numbers come from, and what is still to check."],
	"WeaponData.ammo": ["Ammunition", "Supply class it draws on; resupply refills it."],
	"penetrator": ["Penetrator", "Kinetic (APDS, AP bullets) or shaped charge (HEAT, missiles)."],
	"penetration_mm": ["Penetration (mm)", "Armour it pierces at 1,000 m, mm of steel."],
	"penetration_loss_per_km": ["Loss per km (mm)", "Kinetic rounds pierce less further away."],
	"lethal_radius_m": ["Lethal radius (m)", "HE: people hurt around a burst; 0 for bullets."],
	"effective_range_m": ["Effective range (m)", "Range at which it is still used as intended."],
	"max_range_m": ["Maximum range (m)", "Furthest it can be fired."],
	"min_range_m": ["Minimum range (m)", "Closest it can be used (missiles must arm)."],
	"shots_per_minute": ["Shots per minute", "Aimed shots or bursts in a fight, not cyclic rate."],
	"rounds_per_shot": ["Rounds per shot", "1 for a shell or missile; the burst of a machine gun."],
	"fire_control": ["Fire control", "How it is aimed; sets how hit chance falls with range."],
	"missile_speed_mps":
	["Missile speed (m/s)", "Guided missiles take time to arrive; 0 otherwise."],
	"crew": ["Crew", "Soldiers who work the vehicle."],
	"crew_weapons": ["Crew's weapons", "What the crew carry when they bail out, for a full crew."],
	"seats": ["Passenger seats", "Soldiers of a team it can carry."],
	"front_ke_mm": ["Front vs kinetic (mm)", "Front armour against APDS and AP, mm of steel."],
	"front_heat_mm": ["Front vs HEAT (mm)", "Front armour against shaped charges, mm of steel."],
	"side_ke_mm": ["Side vs kinetic (mm)", "Side and rear armour against APDS and AP."],
	"side_heat_mm": ["Side vs HEAT (mm)", "Side and rear armour against shaped charges."],
	"road_speed_kph": ["Road speed (km/h)", "Top speed on roads."],
	"country_speed_kph": ["Cross-country (km/h)", "Speed across open country."],
	"VehicleData.spot_m": ["Spotting (m)", "How far its crew spots by day with its sights."],
	"night_sight": ["Night sight", "Image intensifier sees by night; thermal also through smoke."],
	"height_m": ["Height (m)", "Taller vehicles are seen further and show over crests."],
	"noise": ["Noise", "How far away its engine and tracks are heard."],
	"weapon_id": ["Weapon", "The weapon type, from the weapon library."],
	"foot_spot_m": ["Spotting on foot (m)", "How far its soldiers see with binoculars by day."],
	"UnitVehicle.vehicle_id": ["Vehicle", "The vehicle type, from the vehicle library."],
	"UnitVehicle.count": ["How many", "Vehicles of this type in the unit; crews come with them."],
	"UnitTeam.title": ["Name", "What the team is called, e.g. Scout team 1."],
	"UnitTeam.men": ["Soldiers", "Soldiers in the team."],
	"UnitTeam.rides": ["Rides in", "Vehicle type it mounts; it fights on foot when out of it."],
	"UnitTeam.weapons": ["Weapons", "What the team carries, with the rounds for each."],
	"WeaponMount.count": ["How many", "Number of these weapons fitted."],
	"rounds": ["Rounds carried", "Rounds stowed for all of them together."],
}


## The label of [param prop] on [param target].
static func label(target: Object, prop: String) -> String:
	var row := _row(target, prop)
	return row[0] if row else prop.capitalize()


## The hover help of [param prop] on [param target]; "" for none.
static func help(target: Object, prop: String) -> String:
	var row := _row(target, prop)
	return row[1] if row else ""


static func _row(target: Object, prop: String) -> Array:
	var script := target.get_script() as Script
	while script:
		var own := "%s.%s" % [script.get_global_name(), prop]
		if TEXTS.has(own):
			return TEXTS[own]
		script = script.get_base_script()
	return TEXTS.get(prop, [])
