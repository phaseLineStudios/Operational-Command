extends GdUnitTestSuite
## Radio orders carried out in a running mission, and what the units answer.

const Fixture := preload("res://tests/domain/sim/sim_fixture.gd")

var fx := Fixture.new()
var w: SimWorld
var sent: Array[String] = []


func _unit(
	template: UnitData, pos: Vector2, callsign: String, side := Stance.Side.FRIEND
) -> SimUnit:
	var u := fx.add(w, template, pos, side)
	u.callsign = callsign
	u.playable = side == Stance.Side.FRIEND
	return u


func _net(commands: Array[CustomCommand] = []) -> RadioNet:
	var net := RadioNet.new(w, Content.voice_lines(), commands)
	net.message_sent.connect(func(m: RadioMessage) -> void: sent.append(m.spoken()))
	return net


# Let the radio talk for [param seconds] of real time.
func _drain(net: RadioNet, seconds := 30.0) -> void:
	for i in roundi(seconds / 0.5):
		net.update(0.5)


func _grid(pos: Vector2) -> String:
	return MapGrid.to_reference(pos, w.terrain_data)


func before_test() -> void:
	w = fx.world()
	sent.clear()


func test_move_orders_move_and_are_acknowledged() -> void:
	var alpha := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var net := _net()
	net.transmit("alpha move north five hundred metres over")
	assert_bool(alpha.mover.has_destination()).is_true()
	assert_vector(alpha.mover.destination_m).is_equal(Vector2(500, 1000))
	_drain(net, 2.0)
	assert_array(sent).has_size(1)
	assert_str(sent[0]).starts_with("ALPHA, ")
	net.transmit("alpha move grid %s" % " ".join(_grid(Vector2(650, 1650)).split("")))
	assert_vector(alpha.mover.destination_m).is_equal(Vector2(650, 1650))
	var bravo := _unit(Fixture.infantry(), Vector2(300, 1700), "BRAVO")
	net = _net()
	net.transmit("bravo move to alpha")
	assert_vector(bravo.mover.destination_m).is_equal(alpha.position_m)


func test_postures_hold_retreat() -> void:
	var alpha := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var net := _net()
	net.transmit("alpha attack north 300 metres")
	assert_int(alpha.posture).is_equal(SimUnit.Posture.ATTACK)
	assert_bool(alpha.mover.has_destination()).is_true()
	net.transmit("alpha hold")
	assert_bool(alpha.mover.has_destination()).is_false()
	net.transmit("alpha defend")
	assert_int(alpha.posture).is_equal(SimUnit.Posture.DEFEND)
	net.transmit("alpha recon east 200")
	assert_int(alpha.posture).is_equal(SimUnit.Posture.RECON)
	net.transmit("alpha cancel")
	assert_bool(alpha.mover.has_destination()).is_false()
	_unit(Fixture.infantry(), Vector2(500, 1200), "BORIS", Stance.Side.ENEMY)
	net.transmit("alpha fall back")
	assert_float(alpha.mover.destination_m.y).is_greater(alpha.position_m.y)
	net.transmit("alpha fall back north 200 metres")  # towards the enemy, because told so
	assert_float(alpha.mover.destination_m.y).is_less(alpha.position_m.y)


func test_fire_engineer_and_route_orders() -> void:
	var mike := _unit(Fixture.mortar(), Vector2(100, 1900), "MIKE")
	var echo := _unit(Fixture.engineers(), Vector2(700, 1500), "ECHO")
	var alpha := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var net := _net()
	net.transmit("mike fire smoke grid %s two rounds" % _grid(Vector2(500, 900)))
	assert_array(w.artillery.missions).has_size(1)
	assert_int(w.artillery.missions[0].rounds).is_equal(2)
	assert_object(w.artillery.missions[0].unit).is_same(mike)
	net.transmit("echo lay mines north 200 metres")
	assert_array(w.engineers.tasks).has_size(1)
	assert_int(w.engineers.tasks[0].kind).is_equal(EngineerTask.Kind.MINE)
	assert_object(w.engineers.tasks[0].unit).is_same(echo)
	net.transmit("alpha move west 300 metres proceed cautiously")
	assert_int(alpha.mover.route).is_equal(PathGrid.Route.COVER)


func test_fire_discipline_orders() -> void:
	var alpha := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	alpha.mover.start(PackedVector2Array([Vector2(500, 1000)]), Vector2(500, 1000), 0, false)
	var net := _net()
	net.transmit("alpha hold fire")
	assert_int(alpha.combat_mode).is_equal(Stance.CombatMode.FORCED_HOLD_FIRE)
	assert_bool(alpha.mover.has_destination()).is_true()  # keeps moving
	net.transmit("alpha return fire only")
	assert_int(alpha.combat_mode).is_equal(Stance.CombatMode.DO_NOT_FIRE_UNLESS_FIRED_UPON)
	net.transmit("alpha weapons free")
	assert_int(alpha.combat_mode).is_equal(Stance.CombatMode.OPEN_FIRE)
	_drain(net)
	var lines := Content.voice_lines()
	(
		assert_bool(lines.acknowledgements_for("OPEN_FIRE").has(sent[2].trim_prefix("ALPHA, ")))
		. is_true()
	)


func test_troops_dismount_and_mount_up_on_orders() -> void:
	var team := UnitTeam.new()
	team.men = 9
	team.rides = "m113a2"
	team.weapons.append(WeaponMount.new("m16a1", 9, 900))
	var alpha := _unit(Fixture.carrier("m113a2", 1, team), Vector2(500, 1500), "ALPHA")
	var net := _net()
	net.transmit("alpha dismount")
	assert_object(alpha.teams[0].vehicle).is_null()
	w.step()
	assert_object(alpha.teams[0].vehicle).is_null()  # stays out, not left to itself
	net.transmit("alpha mount up")
	assert_object(alpha.teams[0].vehicle).is_same(alpha.vehicles[0])


func test_vehicles_heard_but_not_seen_are_reported_roughly() -> void:
	_unit(Fixture.infantry(), Vector2(500, 1900), "ALPHA")
	var tanks := _unit(Fixture.tanks(), Vector2(500, 900), "ROT", Stance.Side.ENEMY)
	w.add_zone(SimZone.new(SimZone.Kind.SMOKE, Vector2(500, 1400), 300.0, 0, INF))
	var net := _net()
	w.orders.move(tanks, Vector2(900, 900))
	Fixture.run(w, 1.0)
	_drain(net)
	var said := "\n".join(sent)
	assert_str(said).contains("about one kilometre")
	assert_str(said).contains("north")
	assert_str(said).not_contains("ROT")
	assert_str(UnitReplies.distance_words(1400.0)).is_equal("one and a half kilometres")
	assert_str(UnitReplies.distance_words(300.0)).is_equal("five hundred metres")
	assert_str(UnitReplies.distance_words(2100.0)).is_equal("two kilometres")


func test_refusals_are_answered() -> void:
	_unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var net := _net()
	var lines := Content.voice_lines()
	net.transmit("alpha fire grid %s" % _grid(Vector2(500, 900)))
	net.transmit("alpha move to boris")  # not spotted (and not there)
	net.transmit("alpha move north")  # no distance
	_drain(net)
	assert_array(sent).has_size(3)
	assert_bool(lines.failures_for("NOT_ARTILLERY").has(sent[0].trim_prefix("ALPHA, "))).is_true()
	assert_bool(lines.failures_for("NO_DESTINATION").has(sent[1].trim_prefix("ALPHA, "))).is_true()
	assert_bool(lines.failures_for("NO_DESTINATION").has(sent[2].trim_prefix("ALPHA, "))).is_true()


func test_unknown_and_enemy_units_take_no_orders() -> void:
	var boris := _unit(Fixture.infantry(), Vector2(500, 300), "BORIS", Stance.Side.ENEMY)
	var net := _net()
	assert_int(net.executor.execute(net.parser.parse("boris move south 500")[0])).is_equal(
		OrderExecutor.Failure.UNKNOWN_UNIT
	)
	net.transmit("zulu hold")
	_drain(net)
	assert_array(sent).is_empty()
	assert_bool(boris.mover.has_destination()).is_false()


func test_reports() -> void:
	var alpha := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var net := _net()
	net.transmit("alpha sit rep")
	net.transmit("alpha report supply")
	_drain(net)
	assert_array(sent).has_size(2)
	assert_str(sent[0]).contains("Status nominal").contains(
		net.reports.grid_words(alpha.position_m)
	)
	assert_str(sent[1]).contains("Ammunition nominal")
	var tanks := _unit(Fixture.tanks(), Vector2(700, 1500), "BRAVO")
	tanks.vehicles[0].state = SimVehicle.State.IMMOBILISED
	assert_str(net.reports.status_report(tanks)).contains("3 of 4 M60A3 up")


func test_contacts_are_described_once_then_called_by_designation() -> void:
	var alpha := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	_unit(Fixture.infantry(), Vector2(520, 1500), "BRAVO")
	alpha.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var boris := _unit(Fixture.infantry(), Vector2(500, 1100), "BORIS", Stance.Side.ENEMY)
	boris.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	for u in w.units:
		u.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	var net := _net()
	Fixture.run(w, 6.0)
	_drain(net)
	var contacts := sent.filter(func(s: String) -> bool: return s.contains("Contact"))
	assert_array(contacts).has_size(1)  # two observers, one call
	assert_str(contacts[0]).contains("infantry stationary at grid").contains("designated BORIS")
	# Out of sight, then back: called by designation.
	boris.position_m = Vector2(1900, 100)  # beyond the 1500 m spotting range
	Fixture.run(w, 6.0)
	boris.position_m = Vector2(500, 1100)
	Fixture.run(w, 6.0)
	sent.clear()
	_drain(net)
	assert_bool(sent.any(func(s: String) -> bool: return s.contains("Contact! BORIS, "))).is_true()
	net.transmit("alpha report contacts")
	sent.clear()
	_drain(net)
	assert_str(sent[0]).contains("1 hostile contact. BORIS, about 35 infantry stationary at grid")


func test_allies_only_call_contacts() -> void:
	var ally := _unit(Fixture.infantry(), Vector2(500, 1500), "RANGE")
	ally.playable = false
	_unit(Fixture.infantry(), Vector2(500, 1100), "BORIS", Stance.Side.ENEMY)
	var net := _net()
	Fixture.run(w, 20.0)  # they see each other and fight
	_drain(net)
	assert_bool(sent.any(func(s: String) -> bool: return s.begins_with("RANGE, Contact"))).is_true()
	assert_bool(sent.all(func(s: String) -> bool: return s.contains("Contact"))).is_true()


func test_custom_commands_are_signalled() -> void:
	_unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var check := CustomCommand.new()
	check.keyword = "radio check"
	var heard: Array[CustomCommand] = []
	var net := _net([check])
	net.custom_command_heard.connect(func(c: CustomCommand, _t: String) -> void: heard.append(c))
	net.transmit("alpha radio check over")
	assert_array(heard).contains_exactly([check])
	assert_str(net.last_transmission).is_equal("alpha radio check over")


func test_queue_sends_urgent_first_and_spaces_transmissions() -> void:
	var a := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var b := _unit(Fixture.infantry(), Vector2(600, 1500), "BRAVO")
	var q := RadioQueue.new()
	q.push(RadioMessage.new(a, "low", VoiceLine.Priority.DEFERRED, 0.0))
	q.push(RadioMessage.new(a, "urgent", VoiceLine.Priority.IMMEDIATE, 0.0))
	q.push(RadioMessage.new(b, "normal", VoiceLine.Priority.ROUTINE, 0.0))
	assert_str(q.pop(0.0).text).is_equal("urgent")
	assert_object(q.pop(0.5)).is_null()  # overall gap
	assert_str(q.pop(1.0).text).is_equal("normal")  # ALPHA is still inside its own gap
	assert_object(q.pop(2.0)).is_null()
	assert_str(q.pop(3.0).text).is_equal("low")
	b.strength = 0.0
	q.push(RadioMessage.new(b, "gone", VoiceLine.Priority.IMMEDIATE, 3.0))
	assert_object(q.pop(10.0)).is_null()


func test_suggestions_follow_the_sentence() -> void:
	_unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var net := _net()
	var s := net.suggestions
	assert_array(s.next_words("")).contains_exactly(["alpha"])
	assert_array(s.next_words("alpha")).contains(["move", "fire", "report"])
	assert_array(s.next_words("alpha move north")).contains(["500"])
	assert_array(s.next_words("alpha move north 500")).contains_exactly(["metres", "kilometres"])
	assert_array(s.next_words("alpha report")).contains(["status", "contact"])
	assert_array(s.next_words("alpha move grid")).contains(["123456"])
	assert_array(s.next_words("alpha attack")).not_contains(["boris"])


func test_voice_lines_cover_every_order_event_and_refusal() -> void:
	var lines := Content.voice_lines()
	assert_object(lines).is_not_null()
	for kind: String in RadioOrder.Kind.keys():
		if kind not in ["CUSTOM", "FIRE", "REPORT"]:
			assert_bool(lines.acknowledgements.has(kind)).override_failure_message(kind).is_true()
	for reason: String in OrderExecutor.Failure.keys():
		if reason not in ["NONE", "UNKNOWN_UNIT"]:
			assert_bool(lines.failures.has(reason)).override_failure_message(reason).is_true()
	var source := FileAccess.get_file_as_string("res://domain/radio/unit_replies.gd")
	var used := RegEx.create_from_string('"([A-Z_]{4,})"').search_all(source)
	for m in used:
		var event := m.get_string(1)
		if event.begins_with("ENGINEER_DONE"):
			continue
		assert_bool(lines.events.has(event)).override_failure_message(event).is_true()
	for kind: String in ["MINE", "DEMOLITION", "BRIDGE"]:
		assert_bool(lines.events.has("ENGINEER_DONE_" + kind)).is_true()
	for hazard: String in ["LOST", "BOGGED", "STUCK"]:
		assert_bool(lines.events.has(hazard)).is_true()


func test_mission_and_radio_are_freed_when_dropped() -> void:
	var world := fx.world()
	fx.add(world, Fixture.infantry(), Vector2(500, 1500))
	fx.add(world, Fixture.infantry(), Vector2(500, 1100), Stance.Side.ENEMY)
	var net := RadioNet.new(world, Content.voice_lines())
	Fixture.run(world, 6.0)
	var world_ref: WeakRef = weakref(world)
	var net_ref: WeakRef = weakref(net)
	world = null
	net = null
	assert_object(world_ref.get_ref()).is_null()
	assert_object(net_ref.get_ref()).is_null()


func test_nothing_is_sent_while_a_message_is_on_air() -> void:
	var net := _net()
	net.broadcast("first")
	net.broadcast("second")
	net.on_air = true
	_drain(net, 10.0)
	assert_array(sent).is_empty()
	net.on_air = false
	net.update(0.5)
	assert_array(sent).is_equal(["first"])


func test_all_stations_orders_every_unit_of_the_player() -> void:
	var alpha := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var bravo := _unit(Fixture.infantry(), Vector2(600, 1500), "BRAVO")
	var enemy := _unit(Fixture.infantry(), Vector2(500, 500), "BORIS", Stance.Side.ENEMY)
	var net := _net()
	var orders := net.transmit("all stations, move north five hundred metres")
	assert_int(orders.size()).is_equal(2)
	assert_vector(alpha.mover.destination_m).is_equal(Vector2(500, 1000))
	assert_vector(bravo.mover.destination_m).is_equal(Vector2(600, 1000))
	assert_bool(enemy.mover.has_destination()).is_false()
	_drain(net, 10.0)
	assert_array(sent).has_size(2)


func test_supply_is_called_once_for_every_unit_served_and_when_they_are_full() -> void:
	var golf := _unit(Fixture.supply(), Vector2(500, 1500), "GOLF")
	for c: String in ["ALPHA", "BRAVO"]:
		_unit(Fixture.tanks(), Vector2(510, 1500), c).fuel = 35.0
	var net := _net()
	for i in 100:
		w.step()
		net.update(0.2)
	assert_int(sent.size()).override_failure_message(str(sent)).is_equal(2)
	assert_str(sent[0]).is_equal("GOLF, Refueling ALPHA and BRAVO.")
	assert_str(sent[1]).contains("ALPHA and BRAVO")
	assert_bool(golf.is_active()).is_true()
	assert_str(UnitReplies.spoken_list(PackedStringArray(["A", "B", "C"]))).is_equal("A, B and C")


func test_danger_breaks_in_ahead_of_routine_traffic_and_artillery_goes_first_quietly() -> void:
	var a := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var b := _unit(Fixture.infantry(), Vector2(600, 1500), "BRAVO")
	var c := _unit(Fixture.infantry(), Vector2(700, 1500), "CHARLIE")
	var q := RadioQueue.new()
	q.push(RadioMessage.new(a, "Status green.", VoiceLine.Priority.ROUTINE, 0.0))
	q.push(RadioMessage.new(b, "Contact!", VoiceLine.Priority.IMMEDIATE, 0.0))
	q.push(RadioMessage.new(c, "Splash!", VoiceLine.Priority.FLASH, 0.0))
	var splash := q.pop(0.0)
	assert_str(splash.spoken()).is_equal("CHARLIE, Splash!")  # artillery never says break
	var contact := q.pop(1.0)
	assert_str(contact.spoken()).is_equal("Break, break, break. BRAVO, Contact!")
	assert_str(contact.written()).is_equal("Break, break, break. Contact!")
	assert_str(q.pop(2.0).spoken()).is_equal("ALPHA, Status green.")
	q.push(RadioMessage.new(b, "Taking fire!", VoiceLine.Priority.IMMEDIATE, 9.0))
	assert_str(q.pop(9.0).spoken()).is_equal("BRAVO, Taking fire!")  # nothing to cut past


func test_every_voice_line_sits_in_the_agreed_tier() -> void:
	var lines := Content.voice_lines()
	var tier := func(event: String) -> VoiceLine.Priority: return lines.events[event].priority
	for e: String in ["MISSION_CONFIRMED", "ROUNDS_SHOT", "ROUNDS_SPLASH", "ROUNDS_IMPACT"]:
		assert_int(tier.call(e)).override_failure_message(e).is_equal(VoiceLine.Priority.FLASH)
	for e: String in [
		"CONTACT_NEW", "CONTACT_KNOWN", "TAKING_FIRE", "FRIENDLY_DOWN", "VEHICLE_LOST"
	]:
		assert_int(tier.call(e)).override_failure_message(e).is_equal(VoiceLine.Priority.IMMEDIATE)
	for e: String in ["ENEMY_DESTROYED", "CONTACT_HEARD", "STRENGTH_REPORT", "STUCK"]:
		assert_int(tier.call(e)).override_failure_message(e).is_equal(VoiceLine.Priority.PRIORITY)
	for e: String in ["POSITION_REACHED", "ENGAGING_TARGET", "AMMO_LOW", "REFUEL_STARTED"]:
		assert_int(tier.call(e)).override_failure_message(e).is_equal(VoiceLine.Priority.DEFERRED)
	var old := {"schema_version": 1, "events": {"X": {"phrases": ["x"], "priority": "HIGH"}}}
	var up := VoiceLines.migrator().migrate(old)
	assert_str(up.data["events"]["X"]["priority"]).is_equal("PRIORITY")
