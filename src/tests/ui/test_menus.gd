extends GdUnitTestSuite
## The menus: saves on campaign select, pins on the campaign map, quick play's list, the
## pause menu and unit selection's slots.

const DIR := "user://test_menu_saves"
const CAMPAIGN_SELECT := preload("res://ui/menus/campaign_select.tscn")
const MISSION_SELECT := preload("res://ui/menus/mission_select.tscn")
const MISSION_SCRIPT := preload("res://ui/menus/mission_select.gd")
const PAUSE_MENU := preload("res://ui/menus/pause_menu.tscn")
const SLOT_ITEM := preload("res://ui/menus/slot_item.tscn")
const UNIT_CARD := preload("res://ui/menus/unit_card.tscn")
const QuickPlay := preload("res://ui/menus/quick_play.gd")

var _old_saves: SaveStore


func before_test() -> void:
	_old_saves = Session.saves
	Session.saves = SaveStore.new(DIR)


func after_test() -> void:
	for f: String in DirAccess.get_files_at(DIR) if DirAccess.dir_exists_absolute(DIR) else []:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR.path_join(f)))
	Session.saves = _old_saves
	Session.campaign = null
	Session.save = null
	get_tree().paused = false


func test_campaign_select_offers_saves_only_when_there_are_some() -> void:
	var screen: Control = auto_free(CAMPAIGN_SELECT.instantiate())
	add_child(screen)
	var cont: Button = screen.get_node("%ContinueLast")
	assert_bool(cont.disabled).is_true()
	var first: CampaignData = Content.all_campaigns()[0]
	Session.saves.create(first.id, "Mine")
	screen.call("_show", 0)
	assert_bool(cont.disabled).is_false()
	assert_str((screen.get_node("%SelectSave") as Button).text).is_equal("LOAD SAVE [1]")


func test_mission_select_pins_the_open_missions() -> void:
	var nato := Content.campaign("nato_1985_west_ger").duplicate() as CampaignData
	nato.scenario_ids = ["us_crested_cap", "berlin_airlift"]  # two missions, the second locked
	Session.campaign = nato
	Session.save = CampaignSave.new()
	var pins := await _pins()
	assert_int(pins).is_equal(1)
	Session.save.completed_missions.append(nato.scenario_ids[0])
	assert_int(await _pins()).is_equal(2)


func _pins() -> int:
	var screen: Control = auto_free(MISSION_SELECT.instantiate())
	add_child(screen)
	await get_tree().process_frame
	var n := screen.get_node("Container/PinsLayer").get_child_count()
	screen.queue_free()
	return n


func test_quick_play_lists_scenarios_outside_campaigns() -> void:
	var lone := ScenarioData.new()
	lone.id = "lone"
	var all: Array[ScenarioData] = Content.all_scenarios()
	all.append(lone)
	var listed := QuickPlay.standalone(all, Content.all_campaigns())
	assert_array(listed).is_equal([lone])


func test_pause_menu_stops_the_game_while_open() -> void:
	var menu: PauseMenu = auto_free(PAUSE_MENU.instantiate())
	add_child(menu)
	menu.open()
	assert_bool(get_tree().paused).is_true()
	assert_bool(menu.visible).is_true()
	menu.close()
	assert_bool(get_tree().paused).is_false()
	assert_bool(menu.visible).is_false()


func test_hovering_a_slot_or_card_keeps_its_size() -> void:
	var slot: SlotItem = auto_free(SLOT_ITEM.instantiate())
	var card: UnitCard = auto_free(UNIT_CARD.instantiate())
	add_child(slot)
	add_child(card)
	var s := UnitSlot.new()
	s.key = "a"
	s.title = "ALPHA"
	slot.configure(s, 1, 1)
	for item: Control in [slot, card]:
		var before := item.get_combined_minimum_size()
		item.mouse_entered.emit()
		assert_vector(item.get_combined_minimum_size()).is_equal(before)
		item.mouse_exited.emit()
		assert_vector(item.get_combined_minimum_size()).is_equal(before)


func test_mission_card_reads_the_start_time_and_weather() -> void:
	var date := MISSION_SCRIPT.when("1983-10-14T06:30:00")
	assert_array(Array(date)).contains_exactly(["14 OCT 1983", "0630"])
	var fog := Weather.new()
	fog.fog_m = 400.0
	assert_str(MISSION_SCRIPT.weather_text(fog)).is_equal("FOG")


func test_unit_facts_list_vehicles_and_weapons() -> void:
	var t := Content.unit("us_m60a3_tank_plt_1983")
	var s := UnitState.new()
	s.vehicles.assign(["WORKING", "WORKING", "IMMOBILISED", "DESTROYED"])
	var text := UnitFacts.vehicles(t, s)
	assert_str(text).contains("4 M60A3 (armour 250/70 mm): 2 working, 1 damaged, 1 lost")
	var arms := UnitFacts.weapons(t)
	assert_str(arms.split("\n")[0]).is_equal("4 M68 105 mm (M774 APFSDS): 3000 m, pierces 380 mm")
