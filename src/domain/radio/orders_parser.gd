class_name OrdersParser
extends RefCounted
## Turns one radio transmission into orders, e.g. "alpha move north five hundred metres,
## bravo fire smoke grid three four five six seven eight two rounds".
##
## A callsign starts an order for that unit; an action word says what it does, and a further
## action word starts another order for the same unit. A second callsign after an action is
## the order's target ("alpha attack boris") unless the order already has a destination or
## an action follows ("alpha move north 500 bravo hold"); one before any action replaces
## the first.
## Other words fill in the order: directions, distances, grid references, places, rounds,
## ammunition, engineer work and route preferences. Orders without a callsign are dropped.

## Words understood, including the mission's callsigns and places.
var grammar: RadioGrammar


func _init(p_grammar: RadioGrammar) -> void:
	grammar = p_grammar


## Orders in [param text], in the order spoken. A mission command that is not also routed
## as an order makes the whole transmission that command.
func parse(text: String) -> Array[RadioOrder]:
	var tokens := grammar.tokens(text)
	var customs: Array[RadioOrder] = []
	var only_custom := false
	for t in tokens:
		if grammar.customs.has(t):
			var c := RadioOrder.new()
			c.kind = RadioOrder.Kind.CUSTOM
			c.custom = grammar.customs[t]
			customs.append(c)
			only_custom = only_custom or not c.custom.route_as_order
	if only_custom:
		return customs
	var orders := _orders(tokens)
	orders.append_array(customs)
	return orders


func _orders(tokens: PackedStringArray) -> Array[RadioOrder]:
	var out: Array[RadioOrder] = []
	var cur := RadioOrder.new()
	var has_kind := false
	var demolish := false  # "blow the bridge" is demolition, not bridging
	var i := 0
	while i < tokens.size():
		var t := tokens[i]
		i += 1
		if t == "unk" or t in RadioGrammar.IGNORED or grammar.customs.has(t):
			continue
		if grammar.callsigns.has(t):
			var cs := grammar.callsigns[t]
			var next := tokens[i] if i < tokens.size() else ""
			if (
				has_kind
				and cur.target_callsign.is_empty()
				and not cur.callsign.is_empty()
				and not cur.has_destination()
				and not RadioGrammar.ACTIONS.has(next)
			):
				cur.target_callsign = cs
				continue
			_finish(cur, has_kind, out)
			cur = RadioOrder.new()
			cur.callsign = cs
			has_kind = false
		elif RadioGrammar.ACTIONS.has(t):
			if has_kind:
				_finish(cur, has_kind, out)
				var subject := cur.callsign
				cur = RadioOrder.new()
				cur.callsign = subject
			cur.kind = RadioGrammar.ACTIONS[t]
			has_kind = true
			demolish = t in ["blow", "demolish"]
			if demolish:
				cur.engineer_task = EngineerTask.Kind.DEMOLITION
		elif RadioGrammar.DIRECTIONS.has(t):
			cur.direction = RadioGrammar.DIRECTIONS[t]
		elif RadioGrammar.ROUTES.has(t):
			cur.route = RadioGrammar.ROUTES[t]
		elif grammar.places.has(t):
			cur.place_m = grammar.places[t]
			cur.place_name = grammar.place_names[t]
		elif RadioGrammar.REPORTS.has(t):
			cur.report = RadioGrammar.REPORTS[t]
		elif RadioGrammar.FIRE_KINDS.has(t):
			cur.fire_kind = RadioGrammar.FIRE_KINDS[t]
		elif RadioGrammar.TASKS.has(t):
			if not demolish:
				cur.engineer_task = RadioGrammar.TASKS[t]
		elif t == "direct":
			cur.direct = true
		elif t == "grid":
			var used := _grid_tokens(tokens, i)
			cur.grid = _digits(tokens, i, used)
			i += used
		elif RadioGrammar.MEASURES.has(t) and _number(tokens, i)[1] > 0:
			var n := _number(tokens, i)
			cur.distance = n[0]
			cur.measure = RadioGrammar.MEASURES[t]
			i += n[1]
		elif _number(tokens, i - 1)[1] > 0:
			var n := _number(tokens, i - 1)
			i += n[1] - 1
			var unit := tokens[i] if i < tokens.size() else ""
			if unit in ["round", "rounds"]:
				cur.rounds = maxi(1, n[0])
				i += 1
			else:
				cur.distance = n[0]
				cur.measure = RadioGrammar.MEASURES.get(unit, RadioOrder.Measure.METRES)
				i += 1 if RadioGrammar.MEASURES.has(unit) else 0
		else:
			cur.unparsed.append(t)
	_finish(cur, has_kind, out)
	return out


## Keep [param o] if it has a callsign and something to do; a bare destination is a move.
func _finish(o: RadioOrder, has_kind: bool, out: Array[RadioOrder]) -> void:
	if o.callsign.is_empty() or not (has_kind or o.has_destination()):
		return
	if not has_kind:
		o.kind = RadioOrder.Kind.MOVE
	out.append(o)


## The number spoken from [param at]: [value, tokens used]; [0, 0] if none.
## Digit words in a row are read digit by digit ("five zero zero" = 500), other number
## words add up ("twenty five" = 25, "two thousand five hundred" = 2500).
func _number(tokens: PackedStringArray, at: int) -> Array[int]:
	var digits := _digits(tokens, at)
	var used := _count_digit_tokens(tokens, at)
	if used >= 2 or (used == 1 and tokens[at].is_valid_int()):
		return [digits.to_int(), used]
	var total := 0
	var group := 0
	var n := 0
	while at + n < tokens.size() and RadioGrammar.NUMBERS.has(tokens[at + n]):
		var v: int = RadioGrammar.NUMBERS[tokens[at + n]]
		if v == 100 or v == 1000:
			total += maxi(group, 1) * v
			group = 0
		else:
			group += v
		n += 1
	if n == 0:
		return [0, 0]
	return [total + group, n]


# Tokens of a grid reference from [param at]: the longest run giving 6, 8 or 10 digits, so
# "grid 1 2 3 4 5 6 three rounds" leaves "three" for the rounds; all digits if none fits.
func _grid_tokens(tokens: PackedStringArray, at: int) -> int:
	var available := _count_digit_tokens(tokens, at)
	var best := available
	var length := 0
	for k in available:
		length += _digits(tokens, at + k, 1).length()
		if length in [6, 8, 10]:
			best = k + 1
	return best


## Digits spoken in [param count] tokens from [param at] (all digit tokens when -1), as
## text so leading zeros of a grid reference survive.
func _digits(tokens: PackedStringArray, at: int, count := -1) -> String:
	var out := ""
	for k in _count_digit_tokens(tokens, at) if count < 0 else count:
		var t := tokens[at + k]
		out += t if t.is_valid_int() else str(RadioGrammar.NUMBERS[t])
	return out


func _count_digit_tokens(tokens: PackedStringArray, at: int) -> int:
	var n := 0
	while at + n < tokens.size():
		var t := tokens[at + n]
		var is_digit_word: bool = RadioGrammar.NUMBERS.get(t, 10) < 10
		if not (is_digit_word or (t.is_valid_int() and not t.begins_with("-"))):
			break
		n += 1
	return n
