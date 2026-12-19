class_name RadioNet
extends RefCounted
## The player's radio net for one mission: what the player says goes in, what the units say
## comes out.
##
## [method transmit] parses a transmission, carries out its orders and queues the answers.
## [method update] runs the radio clock and sends the next queued message through
## [signal message_sent]. Audio (speech recognition, voices, static) is not done here.

## A unit transmits [param message] to the player.
signal message_sent(message: RadioMessage)
## The player said [param text], understood as [param orders] (possibly none).
signal transmission_heard(text: String, orders: Array[RadioOrder])
## The player said a mission command's keyword.
signal custom_command_heard(command: CustomCommand, text: String)
## Jamming started ([code]true[/code]) or ended.
signal jamming_changed(on: bool)

## Words understood on this net.
var grammar := RadioGrammar.new()
var parser: OrdersParser
var executor: OrderExecutor
var reports: UnitReports
var replies: UnitReplies
## Next-word hints for the subtitles.
var suggestions: RadioSuggestions
var queue := RadioQueue.new()
## Seconds of radio time; real time, not game time, since speech runs in real time.
var clock_s: float = 0.0
## The last thing the player said.
var last_transmission: String = ""
## A message is still being spoken: the next one waits (the clock still runs).
var on_air := false
## Who speaks in which voice.
var cast: VoiceCast

var _jammed_until_s := -1.0


func _init(
	world: SimWorld,
	lines: VoiceLines,
	commands: Array[CustomCommand] = [],
	side := Stance.Side.FRIEND,
	seed := 0,
) -> void:
	grammar.add_mission(world, commands)
	parser = OrdersParser.new(grammar)
	executor = OrderExecutor.new(world, side)
	reports = UnitReports.new(world, side)
	replies = UnitReplies.new(world, lines, reports, queue, seed)
	suggestions = RadioSuggestions.new(grammar, world, reports)
	var speakers: Array[SimUnit] = []
	for u in world.units + world.waiting:
		if u.side == side:
			speakers.append(u)
	cast = VoiceCast.new(speakers)


## Hear the player say [param text]: carry out its orders and queue the answers.
func transmit(text: String) -> Array[RadioOrder]:
	if is_jammed():
		return []  # nobody hears it through the noise
	last_transmission = text
	replies.now_s = clock_s
	var orders := _for_each_unit(parser.parse(text))
	for o in orders:
		if o.kind == RadioOrder.Kind.CUSTOM:
			custom_command_heard.emit(o.custom, text)
			continue
		var failure := executor.execute(o)
		replies.answer(o, executor.unit_for(o.callsign), failure)
	transmission_heard.emit(text, orders)
	return orders


## Put [param text] on the net as written (scenario scripts). [param unit] speaks it; without
## one, [param station] does (empty is HQ), in [param voice] if given.
func broadcast(text: String, unit: SimUnit = null, station := "", voice := "") -> void:
	var m := RadioMessage.new(unit, text, VoiceLine.Priority.PRIORITY, clock_s)
	m.plain = true
	m.station = station
	m.voice = voice
	queue.push(m)


## Jam the net for [param seconds] of radio time (0 ends it): the player's transmissions are
## lost and calls wait until it clears.
func jam(seconds: float) -> void:
	var was := is_jammed()
	_jammed_until_s = clock_s + maxf(seconds, 0.0)
	if is_jammed() != was:
		jamming_changed.emit(not was)


## The net is jammed now.
func is_jammed() -> bool:
	return clock_s < _jammed_until_s


## Advance the radio clock by [param real_dt] seconds and send a message if one is due.
func update(real_dt: float) -> void:
	var was := is_jammed()
	clock_s += real_dt
	replies.now_s = clock_s
	replies.flush()
	if was and not is_jammed():
		jamming_changed.emit(false)
	if on_air or is_jammed():
		return
	var m := queue.pop(clock_s)
	if m != null:
		if m.voice == "":
			m.voice = cast.voice_for(m.unit, m.station)
		message_sent.emit(m)


# [param orders] with each order to every unit ("all stations") given to each of them.
func _for_each_unit(orders: Array[RadioOrder]) -> Array[RadioOrder]:
	var out: Array[RadioOrder] = []
	for o in orders:
		if o.callsign != RadioOrder.EVERYONE:
			out.append(o)
			continue
		for cs in executor.callsigns():
			out.append(o.copy_for(cs))
	return out
