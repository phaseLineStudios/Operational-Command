class_name MissionEvents
extends RefCounted
## The events a mission script can handle: a function in the mission script named after an
## event (e.g. [code]function onUnitDestroyed(unit) { ... }[/code]) runs each time it
## happens. Connects the simulation's and the mission's signals to those functions.

## [name, what the handler gets, help, group] per event.
const ENTRIES: Array[Array] = [
	["onMissionStart", "", "The mission clock runs for the first time.", "Mission flow"],
	["onMissionEnd", "", "The mission ends (it cannot wait any more).", "Mission flow"],
	["onTimer", "name", "A timer set with setTimer went off.", "Mission flow"],
	["onObjectiveCompleted", "objective", "An objective was completed.", "Mission flow"],
	["onObjectiveFailed", "objective", "An objective failed.", "Mission flow"],
	["onTriggerActivated", "trigger", "A trigger activated.", "Mission flow"],
	["onTriggerDeactivated", "trigger", "A trigger deactivated.", "Mission flow"],
	["onUnitDestroyed", "unit", "A unit was destroyed.", "Units"],
	["onUnitSurrendered", "unit", "A unit surrendered.", "Units"],
	[
		"onUnitDamaged",
		"unit, casualties, attacker",
		"A unit lost soldiers or vehicles; attacker may be null.",
		"Units"
	],
	[
		"onMoraleChanged",
		"unit, morale",
		'A unit\'s morale changed to "steady", "shaken" or "broken".',
		"Units"
	],
	["onContactGained", "observer, target", "A unit spotted an enemy.", "Units"],
	["onContactLost", "observer, target", "A unit lost sight of an enemy.", "Units"],
	["onUnitArrived", "unit", "A unit reached where it was sent.", "Units"],
	[
		"onMilesKill",
		"unit, shooter",
		"MILES hits put a unit out of the exercise; shooter fired the last hit.",
		"Units"
	],
	["onUnitJoined", "unit", "A held-back unit joined the mission.", "Units"],
	["onUnitBlocked", "unit", "A unit could not find a way to where it was sent.", "Units"],
	[
		"onAmmoChanged",
		"unit, ammo, level",
		'A unit\'s ammunition (e.g. "TANK_GUN") is now "ok", "low", "critical" or "empty".',
		"Supplies and fire"
	],
	[
		"onFuelChanged",
		"unit, level",
		'A unit\'s fuel is now "ok", "low", "critical" or "empty".',
		"Supplies and fire"
	],
	[
		"onResupplyFinished",
		"supplier, receiver",
		"A supply unit finished resupplying another unit.",
		"Supplies and fire"
	],
	["onSupplierEmpty", "supplier", "A supply unit ran out.", "Supplies and fire"],
	[
		"onFireMission",
		"unit, target",
		"A fire mission was confirmed: the unit firing and the target position.",
		"Supplies and fire"
	],
	[
		"onRoundsLanded",
		"unit, target",
		"A fire mission's rounds landed (splash).",
		"Supplies and fire"
	],
	[
		"onEngineerTaskDone",
		"unit, task, succeeded",
		'Engineers finished a task: "mine", "demolition", "bridge" or "clear".',
		"Supplies and fire"
	],
	["onRadio", "text", "The player sent a radio message (in small letters).", "Player actions"],
	[
		"onDrawing",
		"count",
		"The player drew on the map; count is the strokes there now.",
		"Player actions"
	],
	[
		"onCounterPlaced",
		"count",
		"The player placed a unit counter; count is the counters now.",
		"Player actions"
	],
	[
		"onDialogClosed",
		"text",
		"The player closed a dialog; text is what it said.",
		"Player actions"
	],
]


## Put the docs of every event in [param host].
static func document(host: ScriptHost) -> void:
	for row in ENTRIES:
		var name: String = row[0]
		var params: String = row[1]
		var help: String = row[2]
		var d := ScriptDoc.new(name, params, help)
		d.group = row[3]
		host.events[name] = d


## Call the handlers of [param system]'s mission script when things happen in [param world].
static func connect_all(system: TriggerSystem, world: SimWorld) -> void:
	var e := world.events
	var ref: WeakRef = weakref(system)  # no strong ref back from the world
	var u := func(a: SimUnit) -> ScriptUnit:
		var s: TriggerSystem = ref.get_ref()
		return s.host.unit_object(a) if s and a else null
	var fire := func(name: String, args: Array) -> void:
		var s: TriggerSystem = ref.get_ref()
		if s:
			s.fire_event(name, args)
	e.unit_destroyed.connect(func(a: SimUnit) -> void: fire.call("onUnitDestroyed", [u.call(a)]))
	e.unit_surrendered.connect(
		func(a: SimUnit) -> void: fire.call("onUnitSurrendered", [u.call(a)])
	)
	e.unit_damaged.connect(
		func(a: SimUnit, n: int, _cause: int, src: SimUnit) -> void:
			fire.call("onUnitDamaged", [u.call(a), n, u.call(src) if src else null])
	)
	e.morale_changed.connect(
		func(a: SimUnit, _was: int, now: int) -> void:
			fire.call(
				"onMoraleChanged", [u.call(a), str(SimUnit.MoraleState.find_key(now)).to_lower()]
			)
	)
	e.contact_gained.connect(
		func(a: SimUnit, b: SimUnit) -> void: fire.call("onContactGained", [u.call(a), u.call(b)])
	)
	e.contact_lost.connect(
		func(a: SimUnit, b: SimUnit) -> void: fire.call("onContactLost", [u.call(a), u.call(b)])
	)
	e.move_arrived.connect(func(a: SimUnit) -> void: fire.call("onUnitArrived", [u.call(a)]))
	e.miles_killed.connect(
		func(a: SimUnit, src: SimUnit) -> void: fire.call("onMilesKill", [u.call(a), u.call(src)])
	)
	e.unit_joined.connect(func(a: SimUnit) -> void: fire.call("onUnitJoined", [u.call(a)]))
	e.move_blocked.connect(func(a: SimUnit) -> void: fire.call("onUnitBlocked", [u.call(a)]))
	e.ammo_level_changed.connect(
		func(a: SimUnit, ammo: Ammo.Type, level: int) -> void:
			fire.call("onAmmoChanged", [u.call(a), Ammo.type_name(ammo), _level(level)])
	)
	e.fuel_level_changed.connect(
		func(a: SimUnit, level: int) -> void: fire.call("onFuelChanged", [u.call(a), _level(level)])
	)
	e.resupply_finished.connect(
		func(a: SimUnit, b: SimUnit, _fuel: bool) -> void:
			fire.call("onResupplyFinished", [u.call(a), u.call(b)])
	)
	e.supplier_exhausted.connect(
		func(a: SimUnit, _fuel: bool) -> void: fire.call("onSupplierEmpty", [u.call(a)])
	)
	e.fire_mission_confirmed.connect(
		func(m: FireMission) -> void: fire.call("onFireMission", [u.call(m.unit), m.target_m])
	)
	e.rounds_splash.connect(
		func(m: FireMission) -> void: fire.call("onRoundsLanded", [u.call(m.unit), m.target_m])
	)
	e.engineer_task_completed.connect(
		func(t: EngineerTask) -> void:
			var kind := str(EngineerTask.Kind.find_key(t.kind)).to_lower()
			fire.call("onEngineerTaskDone", [u.call(t.unit), kind, t.succeeded])
	)
	world.state_changed.connect(
		func(_was: int, now: int) -> void:
			var s: TriggerSystem = ref.get_ref()
			if s and now == SimWorld.State.RUNNING and not s.started:
				s.started = true
				fire.call("onMissionStart", [])
	)
	system.objectives.changed.connect(
		func(id: String, state: int) -> void:
			var s: TriggerSystem = ref.get_ref()
			var name := ""
			if state == MissionObjectives.State.SUCCESS:
				name = "onObjectiveCompleted"
			elif state == MissionObjectives.State.FAILED:
				name = "onObjectiveFailed"
			if s and name != "":
				fire.call(name, [s.host.objective_object(id)])
	)


static func _level(level: int) -> String:
	return str(SimUnit.Level.find_key(level)).to_lower()
