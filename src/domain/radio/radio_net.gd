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


## Hear the player say [param text]: carry out its orders and queue the answers.
func transmit(text: String) -> Array[RadioOrder]:
	last_transmission = text
	replies.now_s = clock_s
	var orders := parser.parse(text)
	for o in orders:
		if o.kind == RadioOrder.Kind.CUSTOM:
			custom_command_heard.emit(o.custom, text)
			continue
		var failure := executor.execute(o)
		replies.answer(o, executor.unit_for(o.callsign), failure)
	transmission_heard.emit(text, orders)
	return orders


## Put [param text] on the net as written (scenario scripts). [param unit] speaks it; null
## is HQ.
func broadcast(text: String, unit: SimUnit = null) -> void:
	var m := RadioMessage.new(unit, text, VoiceLine.Priority.HIGH, clock_s)
	m.plain = true
	queue.push(m)


## Advance the radio clock by [param real_dt] seconds and send a message if one is due.
func update(real_dt: float) -> void:
	clock_s += real_dt
	replies.now_s = clock_s
	if on_air:
		return
	var m := queue.pop(clock_s)
	if m != null:
		message_sent.emit(m)
