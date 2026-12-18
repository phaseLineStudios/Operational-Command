class_name Mission
extends RefCounted
## One mission being played: the simulation, the radio net, the objectives, the triggers and
## the scripted tasks, moved on together by [method update] every frame.
##
## The mission ends when every objective is decided and no script is still running (after
## [constant END_GRACE_S] mission seconds), when a script calls endMission(), or when the
## player ends it ([method end]).

## The mission is over.
signal ended(outcome: MissionObjectives.Outcome)

## Mission seconds between the last objective being decided and the end.
const END_GRACE_S := 2.0

var world: SimWorld
var radio: RadioNet
var objectives: MissionObjectives
var triggers: TriggerSystem
var tasks: TaskSystem
## One per side, running the units the player and the scenario tasks do not.
var commanders: Dictionary[Stance.Side, Commander] = {}
## Each unit's start and the casualties it caused, for [MissionResult].
var record: MissionRecord

var _decided_s := 0.0


## Play [param scenario] in [param p_world], with its units loaded and the player's deployed
## (the radio learns callsigns here). [param seed] seeds the radio's choice of lines; 0 is
## random.
func _init(p_world: SimWorld, scenario: ScenarioData, lines: VoiceLines, seed := 0) -> void:
	world = p_world
	record = MissionRecord.new(world)
	radio = RadioNet.new(world, lines, scenario.custom_commands, Stance.Side.FRIEND, seed)
	# A named stamp is a place orders can name: "move to Checkpoint Kilo".
	for d in scenario.drawings:
		if d is DrawingStamp and d.visible and (d as DrawingStamp).label.strip_edges() != "":
			radio.grammar.add_place((d as DrawingStamp).label, (d as DrawingStamp).position_m)
	var briefed: Array[Objective] = []
	if scenario.briefing:
		briefed = scenario.briefing.objectives
	objectives = MissionObjectives.new(briefed)
	triggers = TriggerSystem.new(world, scenario, objectives, radio)
	tasks = TaskSystem.new(world, scenario)
	for side: Stance.Side in [Stance.Side.FRIEND, Stance.Side.ENEMY]:
		commanders[side] = Commander.new(scenario.commander_for(side), scenario.difficulty)
	triggers.tasks = tasks
	triggers.commanders = commanders
	world.stepped.connect(_on_step)
	triggers.trigger_activated.connect(tasks.release)
	triggers.trigger_activated.connect(_bring_in.bind(scenario))
	triggers.end_requested.connect(end)


## Move everything on by [param real_dt] real seconds. While the clock stands the triggers are
## still checked, so the radio and the table can drive them.
func update(real_dt: float) -> void:
	radio.update(real_dt)
	triggers.update(real_dt)
	if world.state == SimWorld.State.RUNNING:
		world.advance(real_dt)
	elif world.state != SimWorld.State.COMPLETED:
		triggers.evaluate(0.0)


## End the mission now.
func end() -> void:
	if world.state == SimWorld.State.COMPLETED:
		return
	world.complete()
	triggers.mission_ended()
	ended.emit(objectives.outcome())


func _on_step() -> void:
	tasks.tick(world)
	for c: Commander in commanders.values():
		c.tick(world, tasks)
	triggers.evaluate(SimWorld.TICK_S)
	if objectives.all_decided() and not triggers.busy():
		_decided_s += SimWorld.TICK_S
		if _decided_s >= END_GRACE_S - 0.001:
			end()
	else:
		_decided_s = 0.0


# The units and slot units [param t] held back join the mission.
func _bring_in(t: ScenarioTrigger, scenario: ScenarioData) -> void:
	for i in t.synced_units:
		if i >= 0 and i < scenario.units.size():
			world.join(scenario.units[i].id)
	for i in t.synced_slots:
		if i >= 0 and i < scenario.deployment.slots.size():
			world.join(scenario.deployment.slots[i].key)
