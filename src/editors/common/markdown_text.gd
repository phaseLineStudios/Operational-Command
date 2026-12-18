class_name MarkdownText
extends RefCounted
## Turns the plain Markdown of the docs into BBCode for a [RichTextLabel]: headings, code
## blocks, `code`, **bold**, *italic*, "- " lists, and lines wrapped in the source joined.

const CODE := "#e8d9a8"
const HEADING := "#cfe3ff"


## [param md] as BBCode.
static func to_bbcode(md: String) -> String:
	var out := PackedStringArray()
	var in_code := false
	var joinable := false  # the last line is paragraph or list text a wrapped line continues
	for raw in md.split("\n"):
		if raw.strip_edges().begins_with("```"):
			in_code = not in_code
			out.append("[code][color=%s]" % CODE if in_code else "[/color][/code]")
			joinable = false
			continue
		if in_code:
			out.append(_escape(raw))
			continue
		var body := raw.strip_edges()
		var starts := body == "" or body.begins_with("#") or body.begins_with("- ")
		if joinable and not starts:
			out[-1] += " " + _inline(body)
			continue
		out.append(_line(raw))
		joinable = body != "" and not body.begins_with("#")
	return "\n".join(out)


static func _line(raw: String) -> String:
	for level: int in [3, 2, 1]:
		var mark := "#".repeat(level) + " "
		if raw.begins_with(mark):
			var size: int = {1: 24, 2: 19, 3: 16}[level]
			return (
				"[font_size=%d][b][color=%s]%s[/color][/b][/font_size]"
				% [size, HEADING, _inline(raw.substr(mark.length()))]
			)
	var indent := raw.length() - raw.strip_edges(true, false).length()
	var body := raw.strip_edges(true, false)
	if body.begins_with("- "):
		return "    ".repeat(indent / 2) + "• " + _inline(body.substr(2))
	return _inline(raw)


# `code` and **bold** inside a line.
static func _inline(text: String) -> String:
	var out := ""
	var parts := text.split("`")
	for i in parts.size():
		var part := _escape(parts[i])
		if i % 2 == 1:
			out += "[code][color=%s]%s[/color][/code]" % [CODE, part]
		else:
			var bold := part.split("**")
			for j in bold.size():
				out += "[b]%s[/b]" % bold[j] if j % 2 == 1 else _italic(bold[j])
	return out


static func _italic(text: String) -> String:
	var out := ""
	var parts := text.split("*")
	for i in parts.size():
		out += "[i]%s[/i]" % parts[i] if i % 2 == 1 else parts[i]
	return out


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")
