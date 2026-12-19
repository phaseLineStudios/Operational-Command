extends Control
## Unit selection: drag recruits from the pool into the scenario's slots within the points
## budget, inspect a unit's stats, resupply it and bring it up to strength from the scenario's
## pools, then deploy. The choices live in a [DeploymentPlan].

## Role filter buttons and the roles they show.
const FILTERS := {
	"Armor": "ARMOR", "Inf": "INF", "Mech": "MECH", "Motor": "MOTOR", "Support": "SUPPORT"
}

@export var unit_card_scene: PackedScene
@export var slot_item_scene: PackedScene

## The choices being made.
var plan: DeploymentPlan
var _cards: Dictionary[String, UnitCard] = {}
var _slots: Dictionary[String, SlotItem] = {}
var _inspected := ""

@onready var _pool: VBoxContainer = %Pool.get_node("List")
@onready var _search: LineEdit = %Search
@onready var _filters: Container = %Filters
@onready var _deploy: Button = %Deploy


func _ready() -> void:
	plan = Session.plan()
	(%Title as Label).text = Session.scenario.title
	(%Back as Button).pressed.connect(Session.goto.bind(Session.Screen.BRIEFING))
	(%Reset as Button).pressed.connect(_reset)
	_deploy.pressed.connect(func() -> void: Session.deploy(plan))
	for b: Button in _filters.get_children():
		b.toggle_mode = true
		b.toggled.connect(_on_filter.bind(b))
	(_filters.get_node("All") as Button).set_pressed_no_signal(true)
	_search.text_changed.connect(_filter.unbind(1))
	_pool.set_drag_forwarding(Callable(), _can_return, _return)
	for t in plan.recruits:
		var card: UnitCard = unit_card_scene.instantiate()
		_pool.add_child(card)
		card.selected.connect(_inspect)
		_cards[t.id] = card
	var slots := plan.deployment.slots
	for i in slots.size():
		var item: SlotItem = slot_item_scene.instantiate()
		item.configure(slots[i], i + 1, slots.size())
		item.accepts = plan.can_assign
		item.dropped.connect(_on_dropped)
		item.inspected.connect(_inspect)
		%SlotsList.add_child(item)
		_slots[slots[i].key] = item
	_refresh()


## Pool cards shown for the role filter and search text.
func visible_cards() -> Array[String]:
	var out: Array[String] = []
	for id: String in _cards:
		if _cards[id].visible:
			out.append(id)
	return out


func _refresh() -> void:
	for t in plan.recruits:
		_cards[t.id].show_unit(t, plan.states[t.id])
	for key: String in _slots:
		var id: String = plan.assignments.get(key, "")
		_slots[key].set_unit(plan.recruit(id) if id else null)
	var used := plan.assignments.size()
	(%Slots as Label).text = "Slots %d/%d" % [used, plan.deployment.slots.size()]
	(%Points as Label).text = ("Points: %d/%d" % [plan.points_left(), plan.deployment.unit_points])
	var l := plan.logistics()
	(%Ammo as Label).text = "Equipment: %d" % l.get("equipment", 0.0)
	(%Fuel as Label).text = "Fuel: %d" % l.get("fuel", 0.0)
	(%Medical as Label).text = "Medical: %d" % l.get("medical", 0.0)
	(%Repair as Label).text = "Repair: %d" % l.get("repair", 0.0)
	_deploy.disabled = not plan.complete()
	_filter()
	_show_inspected()


func _filter() -> void:
	var roles: Array[String] = []
	for b: Button in _filters.get_children():
		var role: String = FILTERS.get(String(b.name), "")
		if b.button_pressed and role:
			roles.append(role)
	var text := _search.text.strip_edges().to_lower()
	for t in plan.recruits:
		var role_ok := roles.is_empty() or t.role in roles
		var text_ok := text.is_empty() or text in t.title.to_lower() or text in t.id.to_lower()
		_cards[t.id].visible = role_ok and text_ok and plan.slot_of(t.id) == ""


func _on_filter(on: bool, button: Button) -> void:
	for b: Button in _filters.get_children():
		if b != button:
			b.set_pressed_no_signal(false)
	if not on:
		(_filters.get_node("All") as Button).set_pressed_no_signal(true)
	_filter()


func _on_dropped(key: String, id: String, _from_slot: String) -> void:
	if plan.assign(key, id):
		_inspected = id
	_refresh()


func _can_return(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).get("slot", "") != ""


func _return(_at: Vector2, data: Variant) -> void:
	var d: Dictionary = data
	var key: String = d["slot"]
	plan.unassign(key)
	_refresh()


func _reset() -> void:
	plan.clear()
	_refresh()


func _inspect(id: String) -> void:
	_inspected = id
	_show_inspected()


func _show_inspected() -> void:
	for id: String in _cards:
		_cards[id].set_selected(id == _inspected)
	var t := plan.recruit(_inspected)
	if t == null:
		return
	var s: UnitState = plan.states[_inspected]
	var stats: Dictionary[String, String] = {
		"Veterancy": "Veterancy: %d" % s.experience,
		"Vehicles": UnitFacts.vehicles(t, s),
		"Weapons": UnitFacts.weapons(t),
		"SpottingDistance": "Spotting Distance: %dm" % t.spot_m,
		"EngagementRange": "Engagement Range: %dm" % t.range_m,
		"Morale": "Morale: %d%%" % (t.morale * 100.0),
		"GroundSpeed": "Ground Speed: %dkm/h" % t.speed_kph,
		"Cohesion": "Cohesion: %d%%" % (s.cohesion * 100.0),
	}
	for n: String in stats:
		(%UnitStats.get_node(n) as Label).text = stats[n]
	var changed := func() -> void:
		_refresh()
		_show_inspected()  # rebuild these rows from the plan
	SupplyRows.build_supply(%Supply as Container, plan, _inspected, changed)
	SupplyRows.build_replacements(%Replacements as Container, plan, _inspected, changed)
