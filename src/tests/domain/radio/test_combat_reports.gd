extends GdUnitTestSuite
## What units say about a fight: their own losses (live or MILES) and SALE reports on the enemy.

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
	u.combat_mode = Stance.CombatMode.FORCED_HOLD_FIRE
	return u


func _net() -> RadioNet:
	var net := RadioNet.new(w, Content.voice_lines(), [])
	net.message_sent.connect(func(m: RadioMessage) -> void: sent.append(m.spoken()))
	return net


func _drain(net: RadioNet, seconds := 30.0) -> void:
	for i in roundi(seconds / 0.5):
		net.update(0.5)


func _said(text: String) -> bool:
	return sent.any(func(s: String) -> bool: return s.contains(text))


func before_test() -> void:
	w = fx.world()
	sent.clear()


func test_a_vehicle_lost_is_called_with_what_is_left() -> void:
	var bravo := _unit(Fixture.tanks(), Vector2(500, 1500), "BRAVO")
	var net := _net()
	VehicleDamage.destroy(w, bravo, bravo.vehicles[0], SimEvents.Cause.DIRECT_FIRE, null)
	_drain(net)
	(
		assert_bool(_said("ost one M60A3. 3 of 4 M60A3 up."))
		. override_failure_message(str(sent))
		. is_true()
	)


func test_miles_hits_are_called_as_live_losses_are() -> void:
	var alpha := _unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	alpha.miles = true
	var rot := _unit(Fixture.infantry(), Vector2(500, 1100), "ROT", Stance.Side.ENEMY)
	rot.miles = true
	var net := _net()
	Casualties.apply(w, alpha, 10, SimEvents.Cause.DIRECT_FIRE, rot)  # 26 of 36 left
	_drain(net)
	assert_bool(_said("three quarters strength")).override_failure_message(str(sent)).is_true()
	Casualties.apply(w, alpha, 10, SimEvents.Cause.DIRECT_FIRE, rot)  # 16
	_drain(net)
	assert_bool(_said("half strength")).override_failure_message(str(sent)).is_true()
	Casualties.apply(w, alpha, 8, SimEvents.Cause.DIRECT_FIRE, rot)  # 8: a quarter
	_drain(net)
	assert_bool(_said("ombat ineffective")).override_failure_message(str(sent)).is_true()
	assert_float(alpha.strength).is_equal(36.0)  # nobody hurt


func test_a_vehicle_put_out_by_miles_is_called_lost() -> void:
	var bravo := _unit(Fixture.tanks(), Vector2(500, 1500), "BRAVO")
	bravo.miles = true
	var net := _net()
	bravo.vehicles[1].miles_out = true
	w.events.miles_vehicle_out.emit(bravo, bravo.vehicles[1], null)
	_drain(net)
	(
		assert_bool(_said("ost one M60A3. 3 of 4 M60A3 up."))
		. override_failure_message(str(sent))
		. is_true()
	)


func test_contacts_and_enemy_reports_give_size_activity_location_and_equipment() -> void:
	_unit(Fixture.infantry(), Vector2(500, 1500), "ALPHA")
	var boris := _unit(Fixture.tanks(), Vector2(500, 1100), "BORIS", Stance.Side.ENEMY)
	_unit(Fixture.tanks(), Vector2(3500, 3500), "IVAN", Stance.Side.ENEMY)
	var net := _net()
	Fixture.run(w, 6.0)
	_drain(net)
	var grid := net.reports.grid_words(boris.position_m)
	var call := "Contact! Four M60A3s stationary at grid %s, designated BORIS." % grid
	assert_bool(_said(call)).override_failure_message(str(sent)).is_true()
	boris.vehicles[0].state = SimVehicle.State.DESTROYED
	sent.clear()
	net.transmit("alpha status boris")
	net.transmit("alpha report ivan")
	_drain(net)
	var report := "BORIS, three M60A3s stationary at grid %s. One vehicle knocked out." % grid
	assert_bool(_said(report)).override_failure_message(str(sent)).is_true()
	assert_bool(_said("No contact with IVAN.")).override_failure_message(str(sent)).is_true()
