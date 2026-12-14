extends Control
## Quick play: scenarios that belong to no campaign, played with fresh units and nothing saved.

var _scenarios: Array[ScenarioData] = []

@onready var _list: ItemList = %ScenarioList
@onready var _start: Button = %Start


func _ready() -> void:
	Audio.play_music(Audio.menu_music)
	(%Back as Button).pressed.connect(Session.goto.bind(Session.Screen.MAIN_MENU))
	_start.pressed.connect(_play)
	_list.item_selected.connect(_show)
	_scenarios = standalone(Content.all_scenarios(), Content.all_campaigns())
	for s in _scenarios:
		_list.add_item(s.title)


## The scenarios of [param all] that none of [param campaigns] includes.
static func standalone(
	all: Array[ScenarioData], campaigns: Array[CampaignData]
) -> Array[ScenarioData]:
	var used: Dictionary[String, bool] = {}
	for c in campaigns:
		for id in c.scenario_ids:
			used[id] = true
	return all.filter(func(s: ScenarioData) -> bool: return not used.has(s.id))


func _show(i: int) -> void:
	var s := _scenarios[i]
	(%Preview as TextureRect).texture = Paths.texture(s.preview_path)
	(%Difficulty as Label).text = "Difficulty: %s" % ScenarioData.Difficulty.find_key(s.difficulty)
	(%Description as RichTextLabel).text = s.description
	_start.disabled = false


func _play() -> void:
	var picked := _list.get_selected_items()
	if not picked.is_empty():
		Session.choose_scenario(_scenarios[picked[0]], Session.Mode.QUICK_PLAY)
