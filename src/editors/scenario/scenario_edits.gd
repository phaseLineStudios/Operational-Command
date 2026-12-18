class_name ScenarioEdits
extends RefCounted
## Changes to a [ScenarioData] the scenario editor makes: placing, moving, linking and deleting
## things, keeping every index that points into the lists right (tasks point at units and at
## each other, triggers at units and tasks).

const FRIEND_CALLSIGNS: Array[String] = [
	"ALPHA",
	"BRAVO",
	"CHARLIE",
	"DELTA",
	"ECHO",
	"FOXTROT",
	"GOLF",
	"HOTEL",
	"INDIA",
	"JULIET",
	"KILO",
	"LIMA",
	"MIKE",
	"NOVEMBER",
	"OSCAR",
	"PAPA",
	"QUEBEC",
	"ROMEO",
	"SIERRA",
	"TANGO",
	"UNIFORM",
	"VICTOR",
	"WHISKEY",
	"XRAY",
	"YANKEE",
	"ZULU"
]
const ENEMY_CALLSIGNS: Array[String] = [
	"VICTOR",
	"BORIS",
	"IVAN",
	"SERGEI",
	"ANTON",
	"PAVEL",
	"DIMITRI",
	"MIKHAIL",
	"OSKAR",
	"YURI",
	"EGOR",
	"STEFAN",
	"NIKLAS",
	"ROLF",
	"GUNTER",
	"KLAUS",
	"DIETER",
	"HORST",
	"HELMUT",
	"ERICH",
	"MANFRED",
	"JURGEN",
	"ALARIC",
	"KONRAD",
	"ULRICH",
	"RUDOLF",
	"HENRIK",
	"VOLKMAR",
	"FALKO",
	"LEONID"
]


## The whole scenario as data, for undo.
static func snapshot(data: ScenarioData) -> Dictionary:
	return data.to_dict()


## Put [param data] back to [param state] from [method snapshot].
static func restore(data: ScenarioData, state: Dictionary) -> void:
	var fresh := ScenarioData.from_dict(DictReader.new(state.duplicate(true)))
	EditorDocument.copy_stored(fresh, data)


## The first free callsign for [param side]: ALPHA, BRAVO, ... then ALPHA-1, ...
static func callsign(data: ScenarioData, side: Stance.Side) -> String:
	var pool := FRIEND_CALLSIGNS if side == Stance.Side.FRIEND else ENEMY_CALLSIGNS
	var used: Array[String] = []
	for u in data.units:
		if u.side == side:
			used.append(u.callsign)
	if side == Stance.Side.FRIEND:
		for s in data.deployment.slots:
			used.append(s.callsign)
	var round_n := 0
	while true:
		for base in pool:
			var name := base if round_n == 0 else "%s-%d" % [base, round_n]
			if not name in used:
				return name
		round_n += 1
	return ""


## [param prefix] + the lowest number not in [param used] (e.g. TRG_3).
static func free_id(prefix: String, used: Array[String]) -> String:
	var n := 1
	while "%s%d" % [prefix, n] in used:
		n += 1
	return "%s%d" % [prefix, n]


## Ids of the units placed from [param unit_id] (a template is placed once).
static func is_placed(data: ScenarioData, unit_id: String) -> bool:
	return data.units.any(func(u: PlacedUnit) -> bool: return u.unit_id == unit_id)


## Place [param unit] for [param side] at [param pos_m]; its index.
static func add_unit(data: ScenarioData, unit: UnitData, side: Stance.Side, pos_m: Vector2) -> int:
	var u := PlacedUnit.new()
	u.unit_id = unit.id
	u.side = side
	u.position_m = pos_m
	u.callsign = callsign(data, side)
	var used: Array[String] = []
	for other in data.units:
		used.append(other.id)
	u.id = free_id(unit.id + "_", used)
	data.units.append(u)
	return data.units.size() - 1


## Place a player slot at [param pos_m]; its index.
static func add_slot(data: ScenarioData, pos_m: Vector2) -> int:
	var s := UnitSlot.new()
	var used: Array[String] = []
	for other in data.deployment.slots:
		used.append(other.key)
	s.key = free_id("SLOT_", used)
	s.callsign = callsign(data, Stance.Side.FRIEND)
	s.title = s.callsign
	s.start_position_m = pos_m
	data.deployment.slots.append(s)
	return data.deployment.slots.size() - 1


## Place a trigger at [param pos_m]; its index.
static func add_trigger(data: ScenarioData, pos_m: Vector2) -> int:
	var t := ScenarioTrigger.new()
	var used: Array[String] = []
	for other in data.triggers:
		used.append(other.id)
	t.id = free_id("TRG_", used)
	t.title = t.id
	t.size_m = Vector2(100, 100)
	t.center_m = pos_m
	data.triggers.append(t)
	return data.triggers.size() - 1


## Add [param task] to unit [param unit_index]'s plan after task [param after] (-1: at the end).
## Its index.
static func add_task(data: ScenarioData, task: ScenarioTask, unit_index: int, after := -1) -> int:
	var used: Array[String] = []
	for other in data.tasks:
		used.append(other.id)
	task.id = free_id("TASK_", used)
	task.unit_index = unit_index
	var chain := unit_chain(data, unit_index)
	if after < 0 and not chain.is_empty():
		after = chain[-1]
	data.tasks.append(task)
	var i := data.tasks.size() - 1
	task.prev_index = after
	task.next_index = -1
	if after >= 0:
		task.next_index = data.tasks[after].next_index
		data.tasks[after].next_index = i
		if task.next_index >= 0:
			data.tasks[task.next_index].prev_index = i
	return i


## Task indices of unit [param unit_index]'s plan, in order.
static func unit_chain(data: ScenarioData, unit_index: int) -> Array[int]:
	var out: Array[int] = []
	for i in data.tasks.size():
		if data.tasks[i].unit_index == unit_index and data.tasks[i].prev_index < 0:
			var at := i
			while at >= 0 and at < data.tasks.size() and not at in out:
				out.append(at)
				at = data.tasks[at].next_index
			break
	return out


## The name of [param value] in an enum's [param keys], for people ("FALL_BACK" -> "Fall Back").
static func label(keys: Array, value: int) -> String:
	var key: String = keys[value]
	return key.capitalize()


## Every commander's areas, commander by commander (what [ScenarioPick.Kind] AREA indexes).
static func areas(data: ScenarioData) -> Array[IntentArea]:
	var out: Array[IntentArea] = []
	for c in data.commanders:
		out.append_array(c.areas)
	return out


## The commander of [param side], made if there is none.
static func commander(data: ScenarioData, side: Stance.Side) -> CommanderIntent:
	for c in data.commanders:
		if c.side == side:
			return c
	var c := CommanderIntent.new()
	c.side = side
	data.commanders.append(c)
	return c


## Add an area of [param kind] for [param side]'s commander at [param pos_m]; its index.
static func add_area(
	data: ScenarioData, side: Stance.Side, kind: IntentArea.Kind, pos_m: Vector2
) -> int:
	var a := IntentArea.new()
	a.kind = kind
	a.center_m = pos_m
	a.name = "%s %d" % [label(IntentArea.Kind.keys(), kind), areas(data).size() + 1]
	commander(data, side).areas.append(a)
	return areas(data).find(a)


## Add a minefield of [param side] at [param pos_m]; its index.
static func add_minefield(data: ScenarioData, side: Stance.Side, pos_m: Vector2) -> int:
	var m := ScenarioMinefield.new()
	m.side = side
	m.position_m = pos_m
	data.minefields.append(m)
	return data.minefields.size() - 1


## The resource [param pick] stands for.
static func resource_of(data: ScenarioData, pick: ScenarioPick) -> Resource:
	match pick.kind:
		ScenarioPick.Kind.UNIT:
			return data.units[pick.index]
		ScenarioPick.Kind.SLOT:
			return data.deployment.slots[pick.index]
		ScenarioPick.Kind.TASK:
			return data.tasks[pick.index]
		ScenarioPick.Kind.TRIGGER:
			return data.triggers[pick.index]
		ScenarioPick.Kind.AREA:
			return areas(data)[pick.index]
		_:
			return data.minefields[pick.index]


## How many of [param kind] the scenario has.
static func count(data: ScenarioData, kind: ScenarioPick.Kind) -> int:
	match kind:
		ScenarioPick.Kind.UNIT:
			return data.units.size()
		ScenarioPick.Kind.SLOT:
			return data.deployment.slots.size()
		ScenarioPick.Kind.TASK:
			return data.tasks.size()
		ScenarioPick.Kind.TRIGGER:
			return data.triggers.size()
		ScenarioPick.Kind.AREA:
			return areas(data).size()
		_:
			return data.minefields.size()


## The name of the property holding where [param kind] is.
static func position_property(kind: ScenarioPick.Kind) -> String:
	match kind:
		ScenarioPick.Kind.SLOT:
			return "start_position_m"
		ScenarioPick.Kind.TRIGGER, ScenarioPick.Kind.AREA:
			return "center_m"
		_:
			return "position_m"


## Where [param pick] is on the map.
static func position_of(data: ScenarioData, pick: ScenarioPick) -> Vector2:
	return resource_of(data, pick).get(position_property(pick.kind))


## Move [param pick] to [param pos_m].
static func move(data: ScenarioData, pick: ScenarioPick, pos_m: Vector2) -> void:
	resource_of(data, pick).set(position_property(pick.kind), pos_m)


## Make the trigger among [param a] and [param b] hold back the unit, slot or task that is the
## other; false when the two cannot be linked.
static func link(data: ScenarioData, a: ScenarioPick, b: ScenarioPick) -> bool:
	if a == null or b == null:
		return false
	if b.kind == ScenarioPick.Kind.TRIGGER:
		var swap := a
		a = b
		b = swap
	if a.kind != ScenarioPick.Kind.TRIGGER:
		return false
	var trig := data.triggers[a.index]
	match b.kind:
		ScenarioPick.Kind.UNIT:
			if not b.index in trig.synced_units:
				trig.synced_units.append(b.index)
				return true
		ScenarioPick.Kind.SLOT:
			if not b.index in trig.synced_slots:
				trig.synced_slots.append(b.index)
				return true
		ScenarioPick.Kind.TASK:
			if not b.index in trig.synced_tasks:
				trig.synced_tasks.append(b.index)
				return true
	return false


## Whether [param pick] is a trigger linked to any unit, slot or task.
static func has_links(data: ScenarioData, pick: ScenarioPick) -> bool:
	if pick.kind != ScenarioPick.Kind.TRIGGER:
		return false
	var t := data.triggers[pick.index]
	return not (
		t.synced_units.is_empty() and t.synced_slots.is_empty() and t.synced_tasks.is_empty()
	)


## Unlink trigger [param pick] from everything it holds back.
static func clear_links(data: ScenarioData, pick: ScenarioPick) -> void:
	var t := data.triggers[pick.index]
	t.synced_units.clear()
	t.synced_slots.clear()
	t.synced_tasks.clear()


## Delete [param pick]; a unit takes its tasks with it.
static func delete(data: ScenarioData, pick: ScenarioPick) -> void:
	match pick.kind:
		ScenarioPick.Kind.UNIT:
			var chain := unit_chain(data, pick.index)
			chain.sort()
			for i in range(chain.size() - 1, -1, -1):
				delete_task(data, chain[i])
			data.units.remove_at(pick.index)
			for t in data.tasks:
				if t.unit_index > pick.index:
					t.unit_index -= 1
			for trig in data.triggers:
				trig.synced_units = _drop_index(trig.synced_units, pick.index)
		ScenarioPick.Kind.SLOT:
			data.deployment.slots.remove_at(pick.index)
			for trig in data.triggers:
				trig.synced_slots = _drop_index(trig.synced_slots, pick.index)
		ScenarioPick.Kind.TASK:
			delete_task(data, pick.index)
		ScenarioPick.Kind.TRIGGER:
			data.triggers.remove_at(pick.index)
		ScenarioPick.Kind.AREA:
			var area := areas(data)[pick.index]
			for c in data.commanders:
				c.areas.erase(area)
		ScenarioPick.Kind.MINEFIELD:
			data.minefields.remove_at(pick.index)


## Delete task [param index], joining its neighbours in the chain.
static func delete_task(data: ScenarioData, index: int) -> void:
	var task := data.tasks[index]
	if task.prev_index >= 0:
		data.tasks[task.prev_index].next_index = task.next_index
	if task.next_index >= 0:
		data.tasks[task.next_index].prev_index = task.prev_index
	data.tasks.remove_at(index)
	for t in data.tasks:
		t.prev_index = _shift(t.prev_index, index)
		t.next_index = _shift(t.next_index, index)
	for trig in data.triggers:
		trig.synced_tasks = _drop_index(trig.synced_tasks, index)


static func _shift(i: int, removed: int) -> int:
	return i - 1 if i > removed else i


static func _drop_index(list: Array[int], removed: int) -> Array[int]:
	var out: Array[int] = []
	for i in list:
		if i != removed:
			out.append(_shift(i, removed))
	return out
