class_name SpeechTranscript
extends RefCounted
## The sentence heard so far during one push-to-talk: final pieces the recogniser has
## settled on, plus the partial guess it is still revising.

var _committed := ""
var _segment := ""


## Start a new transmission.
func reset() -> void:
	_committed = ""
	_segment = ""


## The recogniser's current guess for the words after the settled ones; it always holds
## the whole unsettled part, so it replaces the previous guess.
func update_partial(text: String) -> void:
	_segment = text.strip_edges()


## The recogniser settled on [param text]: it replaces the current guess.
func commit(text: String) -> void:
	_committed = _join(_committed, text.strip_edges())
	_segment = ""


## Everything heard so far.
func text() -> String:
	return _join(_committed, _segment)


## The text of a recogniser result, which is JSON ([code]{"text": ...}[/code]) or plain.
static func result_text(raw: String) -> String:
	var s := raw.strip_edges()
	if s.begins_with("{"):
		var j: Variant = JSON.parse_string(s)
		if j is Dictionary:
			var d: Dictionary = j
			var t: String = d.get("text", d.get("partial", ""))
			return t.strip_edges()
	return s


static func _join(a: String, b: String) -> String:
	if a.is_empty():
		return b
	if b.is_empty():
		return a
	return a + " " + b
