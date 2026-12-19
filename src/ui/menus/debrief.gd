extends Control
## The debrief after a mission: outcome, objectives, score, casualties and each unit's mission;
## one unit may be given a commendation. Continue returns to where the mission was chosen,
## Retry plays it again with the same units.

## Awards a unit can be given (the name is shown only; the commendation gives experience).
const AWARDS: Array[String] = [
	"Valorous Unit Award", "Meritorious Unit Commendation", "Superior Unit Award"
]
const UNIT_COLUMNS: Array[String] = ["Unit", "Status", "Kills", "WIA", "KIA", "XP"]
## Lowest the commendation panel shrinks to when lining up with the left column.
const MIN_COMMEND_PANEL_HEIGHT := 120.0

var _result: MissionResult

@onready var _units: Tree = $Root/Content/RightCol/UnitsPanel/VBoxContainer/Units
@onready var _recipient: OptionButton = %Recipient
@onready var _award: OptionButton = %Commendation
@onready var _assign: Button = $Root/Content/RightCol/CommendationPanel/VBoxContainer/Assign
@onready var _left: VBoxContainer = $Root/Content/LeftCol
@onready var _right: VBoxContainer = $Root/Content/RightCol


func _ready() -> void:
	_result = Session.result
	var retry: Button = $Root/BottomBar/Retry
	var go_on: Button = $Root/BottomBar/Continue
	retry.pressed.connect(Session.goto.bind(Session.Screen.TABLE))
	go_on.pressed.connect(Session.leave_mission)
	if Session.mode == Session.Mode.PLAYTEST:
		go_on.text = "Back to Editor"
	_assign.pressed.connect(_on_assign)
	for a in AWARDS:
		_award.add_item(a)
	resized.connect(_line_up)
	if _result:
		_show()
	await get_tree().process_frame
	_line_up()


## Experience [param u] has after the mission (its starting experience plus what it earned).
static func experience_after(u: MissionResult.UnitResult) -> float:
	var start: UnitState = Session.states.get(u.template_id)
	return (start.experience if start else 0.0) + u.experience_gained


func _show() -> void:
	var outcome: String = MissionResult.Outcome.find_key(_result.outcome)
	($Root/BottomBar/Title as Label).text = (
		"%s  //  %s" % [Session.scenario.title.to_upper(), outcome]
	)
	var objectives: ItemList = $Root/Content/LeftCol/ObjectivesPanel/VBoxContainer/Objectives
	for o in _result.objectives:
		var done := o.state == MissionObjectives.State.SUCCESS
		objectives.add_item("%s %s (%d)" % ["[ OK ]" if done else "[FAIL]", o.title, o.score])
	var grid := "Root/Content/LeftCol/ScorePanel/VBoxContainer/ScoreGrid/"
	var lost := _result.casualty_penalty + _result.units_lost_penalty
	var values: Dictionary[String, String] = {
		"BaseValue": "%d / %d" % [_result.objective_points, _result.max_points],
		"PenaltyValue": "-%d" % lost,
		"BonusValue": "-%d" % _result.time_penalty,
		"TotalValue": str(_result.score),
	}
	for n in values:
		(get_node(grid + n) as Label).text = values[n]
	var cas := "Root/Content/LeftCol/CasualtiesPanel/VBoxContainer/"
	(get_node(cas + "Friendlies") as RichTextLabel).text = _losses("Friendly", _result.friendly)
	(get_node(cas + "Enemies") as RichTextLabel).text = _losses("Enemy", _result.enemy)
	_units.columns = UNIT_COLUMNS.size()
	_units.column_titles_visible = true
	_units.hide_root = true
	for i in UNIT_COLUMNS.size():
		_units.set_column_title(i, UNIT_COLUMNS[i])
		_units.set_column_expand_ratio(i, 6 if i == 0 else 1)
	var root := _units.create_item()
	for u in _result.units:
		var row := _units.create_item(root)
		var status: String = MissionResult.UnitResult.Status.find_key(u.status)
		var cells := [
			u.title, status.capitalize(), u.kills, u.losses.wia, u.losses.kia, experience_after(u)
		]
		for i in cells.size():
			row.set_text(i, str(cells[i]) if i < 5 else "%d" % cells[i])
		_recipient.add_item(u.title)
	var can_award := Session.save != null and not _result.units.is_empty()
	_assign.disabled = not can_award
	if Session.save == null:
		_assign.text = "Commendations are kept in campaigns only"


static func _losses(side: String, l: MissionResult.Losses) -> String:
	var text := "[b]%s[/b]\nKIA: %d\nWIA: %d\nVehicles lost: %d" % [side, l.kia, l.wia, l.vehicles]
	var kinds := PackedStringArray()
	for title in l.by_type:
		kinds.append("%d %s" % [l.by_type[title], title])
	if not kinds.is_empty():
		text += " (%s)" % ", ".join(kinds)
	return text + "\nVehicles damaged: %d" % l.damaged


func _on_assign() -> void:
	var u := _result.units[_recipient.selected]
	if not CampaignProgress.commend(Session.save, u.template_id):
		_assign.text = "%s has no campaign record yet" % u.title
		return
	Session.saves.write(Session.save)
	_assign.disabled = true
	_recipient.disabled = true
	_award.disabled = true
	_assign.text = "%s awarded to %s" % [_award.get_item_text(_award.selected), u.title]


## Size the commendation panel so the units list ends level with the casualties panel.
func _line_up() -> void:
	var commend: Control = $Root/Content/RightCol/CommendationPanel
	var left_h := 0.0
	for c: Control in _left.get_children():
		left_h += c.size.y
	left_h += _left.get_theme_constant("separation") * (_left.get_child_count() - 1)
	var h := _right.size.y - left_h - _right.get_theme_constant("separation")
	commend.custom_minimum_size.y = maxf(MIN_COMMEND_PANEL_HEIGHT, h)
