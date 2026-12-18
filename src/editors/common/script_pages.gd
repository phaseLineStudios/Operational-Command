class_name ScriptPages
extends RefCounted
## The scripting help's pages, read from the Markdown files under [constant ROOT]: one file per
## page, in a folder per section (see [constant SECTIONS]). A page of a function, method,
## object type or event gets a header made from the code's own docs (name, one-line summary,
## how to write it, what it gives back); its file adds the rest. [code][[name]][/code] links
## to the page of that name, [code][[name|words]][/code] with other words.


## One page of the help.
class Page:
	extends RefCounted
	## The file name without ".md": what links name.
	var name: String
	## The folder: one of [constant SECTIONS], or "methods" (shown under its object).
	var folder: String
	## Lessons: the number their file name starts with, for their order.
	var number: String
	var title: String
	## The heading the page sits under in the sidebar ("" for none): a function group, an
	## object type for its methods, an event group.
	var group: String
	## One line about the page.
	var summary: String
	## The page as shown: Markdown, header included.
	var text: String


const ROOT := "res://data/script_docs"
## The page the help opens on.
const START := "start"
## Section folders and their sidebar titles, in order.
const SECTIONS: Array[Array] = [
	["lessons", "Getting started"],
	["recipes", "Recipes"],
	["functions", "Functions"],
	["objects", "Objects"],
	["events", "Events"],
]
## Function groups in sidebar order.
const GROUPS: Array[String] = [
	"Mission",
	"Units",
	"Radio and dialogs",
	"Sounds",
	"Map",
	"Waits and timers",
	"Player actions",
	"Commanders",
	"Language",
]
## Object types in sidebar order.
const TYPES: Array[String] = [
	"Unit", "Objective", "Trigger", "Position", "List", "Text", "Math", "Object"
]
## Event groups in sidebar order.
const EVENT_GROUPS: Array[String] = ["Mission flow", "Units", "Supplies and fire", "Player actions"]
## The word standing for an object in a method's syntax, e.g. "unit.say(text)".
const SUBJECTS: Dictionary[String, String] = {
	"Unit": "unit",
	"Objective": "objective",
	"Trigger": "trigger",
	"Position": "position",
	"List": "list",
	"Text": "text",
	"Math": "Math",
	"Object": "Object",
}

## Pages by name.
var pages: Dictionary[String, Page] = {}
## What is wrong: documented names without a page, pages of nothing, links to no page.
var problems: PackedStringArray = []
var host: ScriptHost


## Read every page under [param root] for [param p_host]'s functions.
func _init(p_host: ScriptHost, root := ROOT) -> void:
	host = p_host
	for folder: String in SECTIONS.map(func(s: Array) -> String: return s[0]) + ["methods"]:
		for file in _files(root.path_join(folder)):
			_add(folder, file.get_file().get_basename(), FileAccess.get_file_as_string(file))
	var start := root.path_join(START + ".md")
	if FileAccess.file_exists(start):
		_add("", START, FileAccess.get_file_as_string(start))
	_check()


## The page [param name] links to; null if there is none.
func find(name: String) -> Page:
	return pages.get(name)


## The pages of [param folder] in sidebar order.
func in_section(folder: String) -> Array[Page]:
	var out: Array[Page] = []
	for p: Page in pages.values():
		if p.folder == folder or (folder == "objects" and p.folder == "methods"):
			out.append(p)
	out.sort_custom(func(a: Page, b: Page) -> bool: return _order(a) < _order(b))
	return out


## The page for a [param word] met in code: its own page, else a method of that name
## ("say" -> Unit.say); null if none.
func find_word(word: String) -> Page:
	if pages.has(word):
		return pages[word]
	for type in TYPES:
		if pages.has("%s.%s" % [type, word]):
			return pages["%s.%s" % [type, word]]
	return null


## Pages holding every word of [param words] (case ignored), those with it in the title first.
func search(words: String) -> Array[Page]:
	var want := words.to_lower().split(" ", false)
	var found: Array[Page] = []
	for p: Page in pages.values():
		var all := (p.title + " " + p.text).to_lower()
		if Array(want).all(func(w: String) -> bool: return all.contains(w)):
			found.append(p)
	var first := want[0] if not want.is_empty() else ""
	found.sort_custom(
		func(a: Page, b: Page) -> bool:
			var ta := a.title.to_lower().contains(first)
			var tb := b.title.to_lower().contains(first)
			return ta and not tb if ta != tb else a.title.naturalnocasecmp_to(b.title) < 0
	)
	return found


## The title a link to [param name] shows; "" if there is no such page.
func link_title(name: String) -> String:
	var p := find(name)
	return p.title if p else ""


## Every page as a Markdown file for docs/: path -> text, links made relative, plus a
## README.md that lists them all.
func export_files() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var index := PackedStringArray(["# Scenario scripting help", ""])
	index.append("Made from src/data/script_docs; edit those files, not these.")
	var start := find(START)
	if start:
		out[_path(start)] = _relative(start.text, "")
		index.append("")
		index.append("Start here: [%s](%s.md)" % [start.title, START])
	for section: Array in SECTIONS:
		var folder: String = section[0]
		index.append("")
		index.append("## " + str(section[1]))
		var group := ""
		for p in in_section(folder):
			var heading := p.name if p.folder == "objects" else p.group  # methods follow their object
			if heading != group:
				group = heading
				index.append("")
				index.append("### " + group)
				index.append("")
			var path := _path(p)
			out[path] = _relative(p.text, p.folder)
			index.append("- [%s](%s): %s" % [p.title, path, p.summary])
	out["README.md"] = "\n".join(index) + "\n"
	return out


static func _files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "md":
			out.append(dir.path_join(f))
	return out


func _add(folder: String, name: String, source: String) -> void:
	var p := Page.new()
	p.name = name
	p.folder = folder
	var numbered := RegEx.create_from_string("^(\\d+)_(.+)$").search(name)
	if numbered:  # "03_mission_script" is lesson 3, linked as [[mission_script]]
		p.number = numbered.get_string(1)
		p.name = numbered.get_string(2)
	var body := source.strip_edges()
	var doc: ScriptDoc = host.docs.get(p.name)
	var event: ScriptDoc = host.events.get(p.name)
	match folder:
		"functions":
			_api_page(p, doc, body)
		"objects":
			_type_page(p, body)
		"methods":
			_method_page(p, body)
		"events":
			_event_page(p, event, body)
		_:
			var lines := body.split("\n")
			var heading := lines[0].begins_with("# ")
			p.title = lines[0].trim_prefix("# ").strip_edges() if heading else p.name
			var rest := "\n".join(lines.slice(1)).strip_edges()
			p.summary = _first_paragraph(rest)
			p.text = body
	if pages.has(p.name):
		problems.append("two pages are called '%s'" % p.name)
	pages[p.name] = p


func _api_page(p: Page, d: ScriptDoc, body: String) -> void:
	if d == null:
		problems.append("functions/%s.md: there is no function or value '%s'" % [p.name, p.name])
		d = ScriptDoc.new(p.name, "", "")
	p.title = d.signature().get_slice("(", 0) + ("()" if d.is_function else "")
	p.group = d.group
	p.summary = d.help
	var syntax := d.signature() if d.is_function else d.name
	p.text = _header(p.title, d.group, d.help, syntax, d.returns) + body


func _method_page(p: Page, body: String) -> void:
	var type := p.name.get_slice(".", 0)
	var name := p.name.get_slice(".", 1)
	var d: ScriptDoc = null
	for doc: ScriptDoc in host.types.get(type, []):
		if doc.name == name:
			d = doc
	if d == null:
		problems.append("methods/%s.md: %s has no method '%s'" % [p.name, type, name])
		d = ScriptDoc.new(name, "", "")
	p.title = "%s.%s()" % [type, name]
	p.group = type
	p.summary = d.help
	var syntax := "%s.%s" % [SUBJECTS.get(type, type.to_lower()), d.signature()]
	p.text = _header(p.title, "[[%s]] method" % type, d.help, syntax, d.returns) + body


func _type_page(p: Page, body: String) -> void:
	p.title = p.name
	p.group = ""
	var docs: Array = host.types.get(p.name, [])
	if docs.is_empty():
		problems.append("objects/%s.md: there is no object type '%s'" % [p.name, p.name])
	var lines := body.split("\n")
	var intro := "\n".join(lines.slice(1)) if lines[0].begins_with("# ") else body
	p.summary = _first_paragraph(intro)
	var out := PackedStringArray(["# " + p.title, "", "*Object*", "", intro.strip_edges()])
	var fields := docs.filter(func(d: ScriptDoc) -> bool: return not d.is_function)
	var methods := docs.filter(func(d: ScriptDoc) -> bool: return d.is_function)
	if not fields.is_empty():
		out.append_array(["", "## Fields", "", "| Field | Kind | What it is |", "|---|---|---|"])
		for d: ScriptDoc in fields:
			out.append("| `%s` | %s | %s |" % [d.name, _kind(d.returns), d.help])
	if not methods.is_empty():
		out.append_array(["", "## Methods", ""])
		for d: ScriptDoc in methods:
			out.append("- [[%s.%s]]: %s" % [p.name, d.name, d.help])
	p.text = "\n".join(out) + "\n"


func _event_page(p: Page, d: ScriptDoc, body: String) -> void:
	if d == null:
		problems.append("events/%s.md: there is no event '%s'" % [p.name, p.name])
		d = ScriptDoc.new(p.name, "", "")
	p.title = d.name
	p.group = d.group
	p.summary = d.help
	var syntax := "function %s(%s) {\n    // what to do\n}" % [d.name, d.params]
	var where := "Event, written in the [[mission_script|mission script]]"
	p.text = _header(p.title, where, d.help, syntax, "") + body


static func _header(
	title: String, kind: String, help: String, syntax: String, gives: String
) -> String:
	var out := PackedStringArray(
		["# " + title, "", "*%s*" % kind, "", help, "", "## How to write it"]
	)
	out.append_array(["", "```syntax", syntax, "```", ""])
	if gives != "":
		out.append("**Gives back:** %s" % _kind(gives))
		out.append("")
	return "\n".join(out) + "\n"


# The first paragraph of [param md] as one line of plain words: links become their words.
static func _first_paragraph(md: String) -> String:
	var para := md.strip_edges().split("\n\n")[0].replace("\n", " ")
	var re := RegEx.create_from_string("\\[\\[([^\\]|]+)(?:\\|([^\\]]*))?\\]\\]")
	for m in re.search_all(para):
		var words := m.get_string(2) if m.get_string(2) != "" else m.get_string(1)
		para = para.replace(m.get_string(0), words)
	return para


# A kind of value, linked to its object page when it is one ("Unit or null" -> [[Unit]]...).
static func _kind(kind: String) -> String:
	var out := kind
	for type in TYPES:
		var re := RegEx.create_from_string("\\b%s\\b" % type)
		out = re.sub(out, "[[%s]]" % type, true)
	return out


func _check() -> void:
	for name: String in host.docs:
		if not pages.has(name) and not name in TYPES:
			problems.append(
				"no page for the function or value '%s' (functions/%s.md)" % [name, name]
			)
	for type: String in host.types:
		if not pages.has(type):
			problems.append("no page for the object '%s' (objects/%s.md)" % [type, type])
		for d: ScriptDoc in host.types[type]:
			var name := "%s.%s" % [type, d.name]
			if d.is_function and not pages.has(name):
				problems.append("no page for the method '%s' (methods/%s.md)" % [name, name])
	for name: String in host.events:
		if not pages.has(name):
			problems.append("no page for the event '%s' (events/%s.md)" % [name, name])
	var re := RegEx.create_from_string("\\[\\[([^\\]|]+)(\\|[^\\]]*)?\\]\\]")
	for p: Page in pages.values():
		for m in re.search_all(p.text):
			if not pages.has(m.get_string(1)):
				problems.append("%s links to '%s', which has no page" % [p.name, m.get_string(1)])


func _order(p: Page) -> String:
	var group_at := 99
	match p.folder:
		"functions":
			group_at = GROUPS.find(p.group)
		"objects":
			group_at = TYPES.find(p.name)
		"methods":
			group_at = TYPES.find(p.group)
		"events":
			group_at = EVENT_GROUPS.find(p.group)
		"lessons":
			return p.number
	# an object's own page before its methods
	var own := "0" if p.folder == "objects" and p.group == "" else "1"
	return "%02d%s%s" % [group_at, own, p.title.to_lower()]


# [[name]] links as relative Markdown links from a file in [param folder].
func _relative(text: String, folder: String) -> String:
	var re := RegEx.create_from_string("\\[\\[([^\\]|]+)(?:\\|([^\\]]*))?\\]\\]")
	var out := text
	for m in re.search_all(text):
		var p := find(m.get_string(1))
		var shown := m.get_string(2) if m.get_string(2) != "" else link_title(m.get_string(1))
		var path := _path(p) if p else "%s.md" % m.get_string(1)
		if folder != "":
			path = "../" + path
		out = out.replace(m.get_string(0), "[%s](%s)" % [shown, path])
	return out


# Where [param p] goes in docs/: like its source file.
static func _path(p: Page) -> String:
	var file := (p.number + "_" + p.name) if p.number != "" else p.name
	return "%s/%s.md" % [p.folder, file] if p.folder != "" else file + ".md"
