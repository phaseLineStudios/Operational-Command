class_name OrdersParser
extends RefCounted
## Turns one radio transmission into orders, e.g. "alpha move north five hundred metres,
## bravo fire smoke grid three four five six seven eight two rounds".
##
## A callsign starts an order for that unit; an action word says what it does, and a further
## action word starts another order for the same unit. Callsigns in a row before the action
## all get the order ("alpha bravo charlie move to kilo"); "all stations" is every unit
## ([constant RadioOrder.EVERYONE]). A callsign after an action is the order's target
## ("alpha attack boris", "alpha report boris": what alpha sees of boris) unless the order
## already has a destination or an action follows ("alpha move north 500 bravo hold").
## Other words fill in the order: directions, distances, grid references, places, rounds,
## ammunition, engineer work and route preferences. Orders without a callsign are dropped.

## Number words: token -> value.
const NUMBERS: Dictionary[String, int] = {
	"zero": 0,
	"oh": 0,
	"one": 1,
	"two": 2,
	"three": 3,
	"tree": 3,  # radio pronunciation
	"free": 3,  # how the speech model hears many speakers' "three"; "weapons free" is a phrase
	"four": 4,
	"five": 5,
	"fife": 5,  # radio pronunciation
	"six": 6,
	"seven": 7,
	"eight": 8,
	"nine": 9,
	"niner": 9,
	"ten": 10,
	"eleven": 11,
	"twelve": 12,
	"thirteen": 13,
	"fourteen": 14,
	"fifteen": 15,
	"sixteen": 16,
	"seventeen": 17,
	"eighteen": 18,
	"nineteen": 19,
	"twenty": 20,
	"thirty": 30,
	"forty": 40,
	"fifty": 50,
	"sixty": 60,
	"seventy": 70,
	"eighty": 80,
	"ninety": 90,
	"hundred": 100,
	"thousand": 1000,
}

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


## [param text] in lower case with spoken numbers written as digits, for subtitles:
## "alpha move north five hundred" -> "alpha move north 500".
func with_digits(text: String) -> String:
	var words := RadioGrammar.split(text)
	var out := PackedStringArray()
	var i := 0
	while i < words.size():
		var n := _number(words, i)
		out.append(str(n[0]) if n[1] > 0 else words[i])
		i += maxi(n[1], 1)
	return " ".join(out)


func _orders(tokens: PackedStringArray) -> Array[RadioOrder]:
	var out: Array[RadioOrder] = []
	var cur := RadioOrder.new()
	var group := PackedStringArray()  # every unit the order is for, cur.callsign first
	var has_kind := false
	# "blow the bridge" is demolition and "clear the minefield" clearing: the noun is no task.
	var fixed_task := false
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
			if not has_kind and not cur.callsign.is_empty():
				if not cs in group:
					group.append(cs)
				continue
			_finish(cur, has_kind, out, group)
			cur = RadioOrder.new()
			cur.callsign = cs
			group = PackedStringArray([cs])
			has_kind = false
		elif RadioGrammar.ACTIONS.has(t):
			if has_kind:
				_finish(cur, has_kind, out, group)
				var subject := cur.callsign
				cur = RadioOrder.new()
				cur.callsign = subject
			cur.kind = RadioGrammar.ACTIONS[t]
			has_kind = true
			fixed_task = t in ["blow", "demolish", "clear", "breach"]
			if t in ["blow", "demolish"]:
				cur.engineer_task = EngineerTask.Kind.DEMOLITION
			elif fixed_task:
				cur.engineer_task = EngineerTask.Kind.CLEAR
		elif RadioGrammar.DIRECTIONS.has(t):
			cur.direction = RadioGrammar.DIRECTIONS[t]
		elif RadioGrammar.ROUTES.has(t):
			cur.route = RadioGrammar.ROUTES[t]
		elif grammar.places.has(t):
			cur.place_m = grammar.places[t]
			cur.place_name = grammar.place_names[t]
		elif RadioGrammar.REPORTS.has(t):
			cur.report = RadioGrammar.REPORTS[t]
			if t == "status" and not has_kind:  # "alpha status (boris)": a report on its own
				cur.kind = RadioOrder.Kind.REPORT
				has_kind = true
		elif RadioGrammar.FIRE_KINDS.has(t):
			cur.fire_kind = RadioGrammar.FIRE_KINDS[t]
		elif RadioGrammar.TASKS.has(t):
			if not fixed_task:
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
	_finish(cur, has_kind, out, group)
	return out


## Keep [param o] if it has a callsign and something to do, once for each unit of
## [param group]; a bare destination is a move.
func _finish(
	o: RadioOrder, has_kind: bool, out: Array[RadioOrder], group: PackedStringArray
) -> void:
	if o.callsign.is_empty() or not (has_kind or o.has_destination()):
		return
	if not has_kind:
		o.kind = RadioOrder.Kind.MOVE
	out.append(o)
	for cs in group:
		if cs != o.callsign:
			out.append(o.copy_for(cs))


## The number spoken from [param at]: [value, tokens used]; [0, 0] if none.
## Written digits and digit words in a row are read digit by digit ("five zero zero" =
## 500), but never mixed ("2000 three rounds" is 2000, then 3 rounds); a digit-word run
## right before "rounds" leaves its last word as the count ("five zero zero three rounds").
## Other number words add up ("twenty five" = 25, "two thousand five hundred" = 2500).
func _number(tokens: PackedStringArray, at: int) -> Array[int]:
	var used := _count_digit_tokens(tokens, at, false)
	var written := used > 0 and tokens[at].is_valid_int()
	if not written and used >= 3 and _is_rounds(tokens, at + used):
		used -= 1
	if written or used >= 2:
		return [_digits(tokens, at, used).to_int(), used]
	var total := 0
	var group := 0
	var n := 0
	while at + n < tokens.size() and NUMBERS.has(tokens[at + n]):
		var v: int = NUMBERS[tokens[at + n]]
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
		out += t if t.is_valid_int() else str(NUMBERS[t])
	return out


# Digit tokens in a row from [param at]; with [param mixed] false, only of the same kind
# as the first (written digits or digit words).
func _count_digit_tokens(tokens: PackedStringArray, at: int, mixed := true) -> int:
	var n := 0
	var written := at < tokens.size() and tokens[at].is_valid_int()
	while at + n < tokens.size():
		var t := tokens[at + n]
		var is_word: bool = NUMBERS.get(t, 10) < 10
		var is_written := t.is_valid_int() and not t.begins_with("-")
		if not (is_word or is_written) or (not mixed and is_written != written):
			break
		n += 1
	return n


static func _is_rounds(tokens: PackedStringArray, at: int) -> bool:
	return at < tokens.size() and tokens[at] in ["round", "rounds"]
