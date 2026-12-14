extends Control
## The scenario's intro video with its subtitles; holding push-to-talk skips it. The mouse and
## the skip hint hide when the mouse rests.

## Seconds push-to-talk is held to skip.
const HOLD_TO_SKIP_S := 1.0
## Seconds the mouse rests before the cursor and hint hide.
const MOUSE_HIDE_S := 2.0

var _held_s := 0.0
var _still_s := 0.0
var _cues: Array[SubtitleCue] = []

@onready var _player: VideoStreamPlayer = %Player
@onready var _subtitles: Label = %Subtitles
@onready var _progress: ProgressBar = %HoldProgress
@onready var _hint: Label = %HoldLabel


func _ready() -> void:
	Audio.stop_music()
	var s := Session.scenario
	_cues = s.subtitles
	_player.stream = load(s.video_path) as VideoStream
	_player.finished.connect(_done)
	if _player.stream == null:
		Log.warn("video", "cannot play '%s'" % s.video_path)
		_done.call_deferred()
		return
	_player.play()
	_progress.max_value = HOLD_TO_SKIP_S
	_progress.visible = false


## The subtitle shown at [param t] seconds into the video, or "".
static func cue_at(cues: Array[SubtitleCue], t: float) -> String:
	for c in cues:
		if t >= c.start_time and t < c.end_time:
			return c.text
	return ""


func _process(delta: float) -> void:
	_held_s = _held_s + delta if Input.is_action_pressed(&"ptt") else 0.0
	_progress.value = _held_s
	_progress.visible = _held_s > 0.0
	if _held_s >= HOLD_TO_SKIP_S:
		_done()
		return
	_still_s += delta
	var hide := _still_s >= MOUSE_HIDE_S
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if hide else Input.MOUSE_MODE_VISIBLE
	_hint.visible = not hide
	_subtitles.text = cue_at(_cues, _player.stream_position) if _player.is_playing() else ""


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_still_s = 0.0


func _done() -> void:
	set_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Session.goto(Session.Screen.BRIEFING)
