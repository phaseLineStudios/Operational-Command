class_name EditorIcons
extends RefCounted
## Icons of the editors' buttons, menus, section headings and lists, from Tabler Icons (MIT
## licence: assets/icons/tabler/LICENSE.txt), drawn white and tinted by the theme.

const DIR := "res://assets/icons/tabler/"
## Icon by the words it goes with (button or menu text, section heading), in upper case and
## without a trailing "...".
const FOR_TEXT: Dictionary[String, String] = {
	# buttons and menus
	"ADD": "plus",
	"NEW": "file-plus",
	"EDIT": "pencil",
	"FACTIONS": "flag",
	"DELETE": "trash",
	"REMOVE": "trash",
	"CHOOSE": "folder-open",
	"CLEAR": "x",
	"UP": "arrow-up",
	"DOWN": "arrow-down",
	"OPEN": "folder-open",
	"SAVE": "device-floppy",
	"SAVE AS": "file-export",
	"EXIT": "logout",
	"UNDO": "arrow-back-up",
	"REDO": "arrow-forward-up",
	"TERRAIN SETTINGS": "settings",
	"SCENARIO SETTINGS": "settings",
	"IMPORT REAL TERRAIN": "world-download",
	"IMPORT A REAL PLACE INSTEAD": "world-download",
	"WEATHER": "cloud-rain",
	"BRIEFING": "file-text",
	"CUSTOM COMMANDS": "microphone",
	"COMMANDERS": "chess-king",
	"MISSION SCRIPT": "code",
	"CHECK SCRIPTS": "check",
	"PLAY TEST": "player-play",
	"NEW CAMPAIGN": "plus",
	"DELETE CAMPAIGN": "trash",
	"ADD MISSION": "plus",
	"TIME SUBTITLES": "clock",
	"OPEN IN SCENARIO EDITOR": "external-link",
	"NEW UNIT": "users-plus",
	"EDIT UNIT": "pencil",
	"CLICK": "click",
	"FREEHAND": "scribble",
	"RECTANGLE": "square",
	"ELLIPSE": "circle",
	"SINGLE": "point",
	"SCATTER": "spray",
	"ALONG PATH": "route",
	"STAMP": "pin",
	"RAISE": "arrow-bar-up",
	"LOWER": "arrow-bar-down",
	"SMOOTH": "wave-sine",
	# list entries
	"HOLD AREA": "shield",
	"TAKE AREA": "target",
	"FALL BACK AREA": "arrow-back-up",
	"MINEFIELD": "bomb",
	"TERRAINS": "map",
	"SCENARIOS": "target",
	"UNITS": "users",
	"ERASER": "x",
	# section headings
	"MAP": "map",
	"RELIEF": "mountain",
	"GRID": "layout-grid",
	"SHEET DETAILS": "file-info",
	"UNIT SELECTION": "users-group",
	"SUPPLIES BEFORE THE MISSION": "package",
	"ADVANCED": "adjustments",
	"SITUATION": "binoculars",
	"MISSION": "target",
	"OBJECTIVES": "flag",
	"EXECUTION": "route",
	"ADMIN AND LOGISTICS": "truck",
	"COMMAND AND SIGNAL": "microphone",
	"INTEL BOARD": "pin",
	"AREA": "shape",
	"SCRIPTS": "code",
	"UNDER FIRE": "flame",
	"MAP SYMBOL": "shield",
	"DEPLOYMENT": "users",
	"COMBAT": "sword",
	"EQUIPMENT": "tool",
	"AMMUNITION CARRIED": "package",
	"LOGISTICS": "truck",
	"SELECTION": "pointer",
	"MODE": "adjustments",
	"FEATURE BRUSH": "brush",
	"CAMPAIGN": "flag",
	"CAMPAIGNS": "books",
	"MISSIONS, IN ORDER": "list-numbers",
	"PICKED MISSION": "map-pin",
}


## The icon file [param icon] (a Tabler name, e.g. "plus").
static func named(icon: String) -> Texture2D:
	return load(DIR + icon + ".svg") as Texture2D


## The icon that goes with [param text]; null for none.
static func for_text(text: String) -> Texture2D:
	var key := text.trim_suffix("...").strip_edges().to_upper()
	return named(FOR_TEXT[key]) if FOR_TEXT.has(key) else null


## Give [param button] the icon of its text; returns it.
static func decorate(button: Button) -> Button:
	button.icon = for_text(button.text)
	return button


## Fill the menu of [param button] with [param items] (with their icons); [param pressed] gets
## the item's index.
static func menu(button: MenuButton, items: Array[String], pressed: Callable) -> void:
	button.flat = false  # flat: no hover backdrop, so the dark hover text would vanish
	var popup := button.get_popup()
	for i in items.size():
		var icon := for_text(items[i])
		if icon:
			popup.add_icon_item(icon, items[i], i)
		else:
			popup.add_item(items[i], i)
	popup.id_pressed.connect(pressed)
