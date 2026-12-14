class_name SupplyRows
extends RefCounted
## The resupply and replacements tabs of unit selection: a slider per stock, previewing what
## the pools allow; Commit spends from the [DeploymentPlan]'s pools, Reset gives it back.


## Fill [param box] with equipment and ammunition rows for [param id]; [param changed] runs
## after a commit or reset.
static func build_supply(
	box: Container, plan: DeploymentPlan, id: String, changed: Callable
) -> void:
	_clear(box)
	var t := plan.recruit(id)
	var s: UnitState = plan.states[id]
	var pending := {"equipment": roundi(s.equipment * 100.0)}
	var ammo: Dictionary[Ammo.Type, int] = {}
	var rows := VBoxContainer.new()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	box.add_child(scroll)
	_row(rows, "Equipment", roundi(s.equipment * 100.0), 100, plan.equipment_pool, "%d%%").connect(
		func(v: int) -> void: pending["equipment"] = v
	)
	for type: Ammo.Type in t.ammo_caps:
		var cap: int = t.ammo_caps[type]
		if cap <= 0:
			continue
		var have: int = s.ammo.get(type, 0)
		ammo[type] = have
		var pool: int = plan.ammo_pools.get(type, 0)
		var name := Ammo.type_name(type).capitalize()
		_row(rows, name, have, cap, pool, "%d/" + str(cap)).connect(
			func(v: int) -> void: ammo[type] = v
		)
	_buttons(
		box,
		"Commit Resupply",
		func() -> void:
			var equipment: int = pending["equipment"]
			plan.resupply(id, equipment, ammo),
		plan.reset_supply.bind(id),
		changed
	)


## Fill [param box] with the personnel row for [param id].
static func build_replacements(
	box: Container, plan: DeploymentPlan, id: String, changed: Callable
) -> void:
	_clear(box)
	var t := plan.recruit(id)
	var have := roundi(plan.states[id].strength)
	var pending := [have]
	_row(box, "Personnel", have, t.strength, plan.replacement_pool, "%d/" + str(t.strength)).connect(
		func(v: int) -> void: pending[0] = v
	)
	_buttons(
		box,
		"Commit Replacements",
		func() -> void:
			var target: int = pending[0]
			plan.reinforce(id, target - have),
		plan.reset_replacements.bind(id),
		changed
	)


## A row: name, pool left and value, over a slider from [param have] up to [param cap] as far
## as [param pool] reaches. Returns the signal the chosen value comes out of.
static func _row(
	box: Container, title: String, have: int, cap: int, pool: int, value_format: String
) -> Signal:
	var head := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = title + ":"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pool_label := Label.new()
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 80
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for c: Control in [name_label, pool_label, value_label]:
		head.add_child(c)
	var slider := HSlider.new()
	slider.max_value = cap
	slider.step = 1
	slider.value = have
	slider.editable = have < cap and pool > 0
	slider.add_user_signal("chosen", [{"name": "value", "type": TYPE_INT}])
	var show := func(v: float) -> void:
		var target := clampi(roundi(v), have, mini(cap, have + pool))
		slider.set_value_no_signal(target)
		pool_label.text = "Pool: %d" % (pool - (target - have))
		value_label.text = value_format % target
		slider.emit_signal("chosen", target)
	slider.value_changed.connect(show)
	show.call(have)
	box.add_child(head)
	box.add_child(slider)
	return Signal(slider, "chosen")


static func _buttons(
	box: Container, commit_text: String, commit: Callable, reset: Callable, changed: Callable
) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	for pair: Array in [["Reset", reset], [commit_text, commit]]:
		var b := Button.new()
		b.text = pair[0]
		var action: Callable = pair[1]
		b.pressed.connect(
			func() -> void:
				action.call()
				changed.call()
		)
		row.add_child(b)
	box.add_child(row)


static func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
