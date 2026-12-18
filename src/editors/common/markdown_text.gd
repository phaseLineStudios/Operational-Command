class_name MarkdownText
extends RefCounted
## Turns the help's Markdown into BBCode for a [RichTextLabel]: headings, paragraphs (lines
## wrapped in the source are joined), "- " and "1. " lists, "> " tips, tables,
## [code]`code`[/code], **bold**, *italic*, [code][[page]][/code] links ([code]page:[/code]
## meta) and code blocks. A code block marked [code]syntax[/code] shows how to write
## something, one marked [code]wrong[/code] a mistake (red, no copy button); the others are
## examples with a copy button ([code]copy:N[/code] meta, N counting every block).

const CODE := "#e8d9a8"
const HEADING := "#cfe3ff"
const LINK := "#8fc8ff"
const COMMENT := "#7d8a99"
const WRONG := "#ff8a80"
const TIP := "#a9d6a0"
const PIPE := "\u0001"


## [param md] as BBCode; [param link_title] gives a linked page's title ("" if none).
static func to_bbcode(md: String, link_title := Callable()) -> String:
	var out := PackedStringArray()
	var lines := md.split("\n")
	var block := -1
	var i := 0
	var joinable := false  # the last line is text a wrapped source line continues
	while i < lines.size():
		var raw := lines[i]
		var body := raw.strip_edges()
		if body.begins_with("```"):
			block += 1
			var kind := body.trim_prefix("```").strip_edges()
			var code := PackedStringArray()
			i += 1
			while i < lines.size() and not lines[i].strip_edges().begins_with("```"):
				code.append(lines[i])
				i += 1
			out.append(_code_block(code, kind, block))
			joinable = false
		elif body.begins_with("|"):
			var rows := PackedStringArray()
			while i < lines.size() and lines[i].strip_edges().begins_with("|"):
				rows.append(lines[i].strip_edges())
				i += 1
			out.append(_table(rows, link_title))
			joinable = false
			continue
		elif joinable and not _starts_block(body):
			out[-1] += " " + _inline(body, link_title)
		else:
			out.append(_line(raw, link_title))
			joinable = body != "" and not body.begins_with("#")
		i += 1
	return "\n".join(out)


## The code blocks of [param md] in order: [kind ("", "syntax" or "wrong"), code].
static func code_blocks(md: String) -> Array[Array]:
	var out: Array[Array] = []
	var lines := md.split("\n")
	var i := 0
	while i < lines.size():
		var body := lines[i].strip_edges()
		if body.begins_with("```"):
			var code := PackedStringArray()
			i += 1
			while i < lines.size() and not lines[i].strip_edges().begins_with("```"):
				code.append(lines[i])
				i += 1
			out.append([body.trim_prefix("```").strip_edges(), "\n".join(code)])
		i += 1
	return out


static func _starts_block(body: String) -> bool:
	return (
		body == ""
		or body.begins_with("#")
		or body.begins_with("- ")
		or body.begins_with("> ")
		or RegEx.create_from_string("^\\d+\\. ").search(body) != null
	)


static func _line(raw: String, link_title: Callable) -> String:
	for level: int in [3, 2, 1]:
		var mark := "#".repeat(level) + " "
		if raw.begins_with(mark):
			var size: int = {1: 26, 2: 20, 3: 17}[level]
			return (
				"[font_size=%d][b][color=%s]%s[/color][/b][/font_size]"
				% [size, HEADING, _inline(raw.substr(mark.length()), link_title)]
			)
	var indent := raw.length() - raw.strip_edges(true, false).length()
	var body := raw.strip_edges()
	var pad := "    ".repeat(indent / 2)
	if body.begins_with("- "):
		return pad + "  •  " + _inline(body.substr(2), link_title)
	var numbered := RegEx.create_from_string("^(\\d+)\\. (.*)$").search(body)
	if numbered:
		var item := _inline(numbered.get_string(2), link_title)
		return "%s  %s.  %s" % [pad, numbered.get_string(1), item]
	if body.begins_with("> "):
		var tip := _inline(body.substr(2), link_title)
		return "[indent][color=%s]%s[/color][/indent]" % [TIP, tip]
	return _inline(raw, link_title)


static func _code_block(code: PackedStringArray, kind: String, index: int) -> String:
	var shown := PackedStringArray()
	for line in code:
		shown.append(_code_line(line, kind == "wrong"))
	var head := ""
	if kind == "wrong":
		head = "[color=%s]✗ Wrong:[/color]\n" % WRONG
	elif kind != "syntax":
		head = "[url=copy:%d][color=%s]⧉ Copy this example[/color][/url]\n" % [index, LINK]
	return "%s[indent][code]%s[/code][/indent]" % [head, "\n".join(shown)]


# Colours one line of code: comments dim, text in quotes amber, the rest light.
static func _code_line(line: String, wrong: bool) -> String:
	var base := WRONG if wrong else "#dfe7f1"
	var comment_at := _comment_start(line)
	var code := line.substr(0, comment_at) if comment_at >= 0 else line
	var out := ""
	var quoted := RegEx.create_from_string("(\"[^\"]*\"|'[^']*')")
	var at := 0
	for m in quoted.search_all(code):
		out += "[color=%s]%s[/color]" % [base, _escape(code.substr(at, m.get_start() - at))]
		out += "[color=%s]%s[/color]" % [CODE, _escape(m.get_string())]
		at = m.get_end()
	out += "[color=%s]%s[/color]" % [base, _escape(code.substr(at))]
	if comment_at >= 0:
		out += "[color=%s]%s[/color]" % [COMMENT, _escape(line.substr(comment_at))]
	return out


# Where a // comment starts outside quotes; -1 if none.
static func _comment_start(line: String) -> int:
	var quote := ""
	for i in line.length():
		var c := line[i]
		if quote != "":
			if c == quote:
				quote = ""
		elif c == '"' or c == "'":
			quote = c
		elif c == "/" and i + 1 < line.length() and line[i + 1] == "/":
			return i
	return -1


static func _table(rows: PackedStringArray, link_title: Callable) -> String:
	var cells: Array[PackedStringArray] = []
	for row in rows:
		if RegEx.create_from_string("^\\|[\\s:|-]+\\|$").search(row):
			continue  # the |---|---| line under the header
		var clean := PackedStringArray()
		var cut := row.trim_prefix("|").trim_suffix("|").replace("\\|", PIPE)  # \| is a | in a cell
		for part in cut.split("|"):
			clean.append(part.strip_edges().replace(PIPE, "\\|"))
		cells.append(clean)
	if cells.is_empty():
		return ""
	var out := "[table=%d]" % cells[0].size()
	for r in cells.size():
		for cell in cells[r]:
			var text := _inline(cell, link_title)
			out += "[cell padding=0,3,24,3]%s[/cell]" % ("[b]%s[/b]" % text if r == 0 else text)
	return out + "[/table]"


# `code`, [[links]], **bold** and *italic* inside a line.
static func _inline(text: String, link_title := Callable()) -> String:
	var out := ""
	var parts := text.replace("\\|", "|").split("`")
	for i in parts.size():
		if i % 2 == 1:
			out += "[code][color=%s]%s[/color][/code]" % [CODE, _escape(parts[i])]
			continue
		var bold := _links(_escape(parts[i]), link_title).split("**")
		for j in bold.size():
			out += "[b]%s[/b]" % bold[j] if j % 2 == 1 else _italic(bold[j])
	return out


# [[page]] / [[page|words]] (after escaping: "[lb][lb]page]]") as page links.
static func _links(text: String, link_title: Callable) -> String:
	var re := RegEx.create_from_string("\\[lb\\]\\[lb\\]([^\\]|]+)(?:\\|([^\\]]*))?\\]\\]")
	var out := text
	for m in re.search_all(text):
		var name := m.get_string(1)
		var shown := m.get_string(2)
		if shown == "":
			var title: String = link_title.call(name) if link_title.is_valid() else ""
			shown = title if title != "" else name
		var link := "[url=page:%s][color=%s]%s[/color][/url]" % [name, LINK, shown]
		out = out.replace(m.get_string(0), link)
	return out


# *italic*, but not the * of multiplication between spaces ("2 * 3").
static func _italic(text: String) -> String:
	var re := RegEx.create_from_string("(?<![\\w*])\\*(?=\\S)([^*]+?)(?<=\\S)\\*(?![\\w*])")
	return re.sub(text, "[i]$1[/i]", true)


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")
