class_name SubtitleTimer
extends VBoxContainer
## Time a mission's intro-video subtitles by watching it: play / pause and scrub the video, set a
## cue's start or end at the playhead, and see the cue shown over the picture. Works on its own
## copy of the cues ([member cues]).

## Picture size in pixels (16:9).
const VIDEO_SIZE := Vector2(640, 360)

## The cues being timed, sorted by start; copies, so nothing changes until they are taken.
var cues: Array[SubtitleCue] = []
## The cue picked in the list; -1 for none.
var selected := -1
var _video := VideoStreamPlayer.new()
var _caption := Label.new()
var _play := Button.new()
var _time := Label.new()
var _seek := HSlider.new()
var _list := ItemList.new()
var _start := SpinBox.new()
var _end := SpinBox.new()
var _text := TextEdit.new()
var _seeking := false


func _init() -> void:
	var screen := Control.new()
	screen.custom_minimum_size = VIDEO_SIZE
	_video.set_anchors_preset(Control.PRESET_FULL_RECT)
	_video.expand = true
	screen.add_child(_video)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_top = -64
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	screen.add_child(_caption)
	add_child(screen)
	var bar := HBoxContainer.new()
	_play.text = "Play"
	_play.pressed.connect(_toggle_play)
	bar.add_child(_play)
	_seek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seek.step = 0.1
	_seek.drag_started.connect(func() -> void: _seeking = true)
	_seek.drag_ended.connect(
		func(_changed: bool) -> void:
			_seeking = false
			_video.stream_position = _seek.value
	)
	bar.add_child(_seek)
	bar.add_child(_time)
	add_child(bar)
	_list.custom_minimum_size.y = 140
	_list.item_selected.connect(pick)
	add_child(_list)
	var times := HBoxContainer.new()
	for spin: SpinBox in [_start, _end]:
		spin.max_value = 3600
		spin.step = 0.1
		spin.suffix = "s"
	_row(times, "Start", _start, "Set Start", func() -> void: _start.value = playhead())
	_row(times, "End", _end, "Set End", func() -> void: _end.value = playhead())
	add_child(times)
	_text.custom_minimum_size.y = 60
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	add_child(_text)
	var actions := HBoxContainer.new()
	var labels: Array[String] = ["Add", "Update", "Delete"]
	var calls: Array[Callable] = [add_cue, update_cue, delete_cue]
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.pressed.connect(calls[i])
		actions.add_child(b)
	add_child(actions)


## Time the cues [param from] (copied) against the video at [param video_path] ("" for none).
func setup(video_path: String, from: Array[SubtitleCue]) -> void:
	for cue in from:
		cues.append(cue.duplicate() as SubtitleCue)
	if video_path and ResourceLoader.exists(video_path):
		_video.stream = load(video_path) as VideoStream
	_refresh()


## Where the video is, in seconds.
func playhead() -> float:
	return _video.stream_position


## The text of the cue showing at [param t] seconds; "" if none.
func caption_at(t: float) -> String:
	for cue in cues:
		if cue.start_time <= t and t < cue.end_time:
			return cue.text
	return ""


## Show cue [param index] in the fields.
func pick(index: int) -> void:
	selected = index
	if index < 0:
		return
	_start.value = cues[index].start_time
	_end.value = cues[index].end_time
	_text.text = cues[index].text


## A new cue from the fields.
func add_cue() -> void:
	var cue := SubtitleCue.new()
	_fill(cue)
	cues.append(cue)
	_refresh(cue)


## Write the fields into the picked cue.
func update_cue() -> void:
	if selected >= 0:
		_fill(cues[selected])
		_refresh(cues[selected])


## Remove the picked cue.
func delete_cue() -> void:
	if selected >= 0:
		cues.remove_at(selected)
		selected = -1
		_refresh()


func _process(_delta: float) -> void:
	var t := playhead()
	var length := _video.get_stream_length()
	_seek.max_value = maxf(length, 0.1)
	if not _seeking:
		_seek.set_value_no_signal(t)
	_time.text = "%s / %s" % [_clock(t), _clock(length)]
	_caption.text = caption_at(t)
	_play.text = "Pause" if _video.is_playing() and not _video.paused else "Play"


func _toggle_play() -> void:
	if not _video.is_playing():
		_video.play()
	else:
		_video.paused = not _video.paused


func _fill(cue: SubtitleCue) -> void:
	cue.start_time = _start.value
	cue.end_time = maxf(_end.value, _start.value)
	cue.text = _text.text.strip_edges()


func _refresh(keep: SubtitleCue = null) -> void:
	cues.sort_custom(
		func(a: SubtitleCue, b: SubtitleCue) -> bool: return a.start_time < b.start_time
	)
	_list.clear()
	for cue in cues:
		_list.add_item(
			"%s–%s  %s" % [_clock(cue.start_time), _clock(cue.end_time), cue.text.left(50)]
		)
	selected = cues.find(keep) if keep else -1
	if selected >= 0:
		_list.select(selected)


static func _clock(seconds: float) -> String:
	return "%d:%04.1f" % [int(seconds / 60.0), fmod(seconds, 60.0)]


static func _row(
	box: HBoxContainer, text: String, spin: SpinBox, button: String, at: Callable
) -> void:
	var label := Label.new()
	label.text = text
	box.add_child(label)
	box.add_child(spin)
	var b := Button.new()
	b.text = button
	b.pressed.connect(at)
	box.add_child(b)
