class_name TaskSystem
extends RefCounted
## Runs the scenario's task chains, one [TaskRunner] per unit that has tasks. Tasks listed in
## a trigger's synced tasks wait until that trigger activates.

## One runner per unit with tasks, in unit order.
var runners: Array[TaskRunner] = []

var _held_by: Dictionary[ScenarioTrigger, Array] = {}  # trigger -> [runner, task] pairs


func _init(world: SimWorld, scenario: ScenarioData) -> void:
	for ui in scenario.units.size():
		var u := world.unit(scenario.units[ui].id)
		var chain := TaskSystem.chain_for(scenario.tasks, ui)
		if u and not chain.is_empty() and u.control != PlacedUnit.RunBy.COMMANDER:
			runners.append(TaskRunner.new(u, chain))
	for t in scenario.triggers:
		for idx in t.synced_tasks:
			if idx < 0 or idx >= scenario.tasks.size():
				continue
			var task := scenario.tasks[idx]
			for r in runners:
				if task in r.tasks:
					r.hold(task)
					if not _held_by.has(t):
						_held_by[t] = []
					_held_by[t].append([r, task])


## Let the tasks held by [param trigger] start.
func release(trigger: ScenarioTrigger) -> void:
	for pair: Array in _held_by.get(trigger, []):
		(pair[0] as TaskRunner).release(pair[1] as ScenarioTask)
	_held_by.erase(trigger)


func tick(world: SimWorld) -> void:
	for r in runners:
		if not r.unit in world.waiting:  # a held-back unit starts its tasks when it joins
			r.tick(world)


## The runner of [param u], or null.
func runner_for(u: SimUnit) -> TaskRunner:
	for r in runners:
		if r.unit == u:
			return r
	return null


## The tasks of unit [param unit_index] in chain order: each chain from a task with no
## previous one along its next links, chains in list order; then anything left (a chain
## looped onto itself). Tasks of unknown type are skipped.
static func chain_for(tasks: Array[ScenarioTask], unit_index: int) -> Array[ScenarioTask]:
	var out: Array[ScenarioTask] = []
	var seen: Dictionary[int, bool] = {}
	var mine := func(i: int) -> bool:
		return i >= 0 and i < tasks.size() and tasks[i].unit_index == unit_index
	for heads_only: bool in [true, false]:
		for i in tasks.size():
			if not mine.call(i) or seen.has(i) or (heads_only and mine.call(tasks[i].prev_index)):
				continue
			var at := i
			while mine.call(at) and not seen.has(at):
				seen[at] = true
				if tasks[at].unknown_data.is_empty():
					out.append(tasks[at])
				at = tasks[at].next_index
	return out
