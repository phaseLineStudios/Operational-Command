class_name TypeOut
extends RefCounted
## Text that appears letter by letter, as on a terminal.


## Reveal [param label]'s text (a [Label] or [RichTextLabel]) at [param chars_per_s]; returns
## the tween, or null when there is nothing to reveal.
static func play(label: Control, chars_per_s := 240.0, delay := 0.0) -> Tween:
	var count := 0
	if label is Label:
		count = (label as Label).get_total_character_count()
	elif label is RichTextLabel:
		count = (label as RichTextLabel).get_total_character_count()
	if count == 0:
		return null
	label.set(&"visible_ratio", 0.0)
	var t := label.create_tween()
	t.tween_interval(delay)
	t.tween_property(label, ^"visible_ratio", 1.0, count / chars_per_s)
	return t
