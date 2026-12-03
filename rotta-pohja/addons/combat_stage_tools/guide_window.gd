@tool
extends AcceptDialog

# Project > Tools > Project Guide: shows combat/GUIDE.md, the how-to for working on the
# project, inside the editor. The file is plain Markdown so it also reads well on GitHub;
# the few kinds of Markdown it uses are turned into rich text here.

const GUIDE := "res://combat/GUIDE.md"
const SIZE := Vector2(900, 720)

var text: RichTextLabel


func _init() -> void:
	title = "Project Guide"
	ok_button_text = "Close"
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.selection_enabled = true
	text.context_menu_enabled = true
	add_child(text)


# Reads the file each time, so edits to it show the next time the guide is opened.
func open() -> void:
	text.text = to_bbcode(FileAccess.get_file_as_string(GUIDE))
	text.scroll_to_line(0)
	popup_centered(SIZE * EditorInterface.get_editor_scale())


# Headings, paragraphs, bullet and numbered lists, tables, **bold**, *italics* and `code`.
# A paragraph or list item may be wrapped over several lines, as in the file.
static func to_bbcode(markdown: String) -> String:
	var out := PackedStringArray()
	# The paragraph or list item being read, a line at a time.
	var block := PackedStringArray()
	var in_item := false
	var nested := false
	var table: Array[PackedStringArray] = []
	for line in markdown.split("\n") + PackedStringArray([""]):
		var stripped := line.strip_edges()
		var is_item := stripped.begins_with("- ") or is_numbered(stripped)
		var continues_item := in_item and line.begins_with("  ") and not stripped.is_empty() and not is_item
		# Whatever was being read ends here, unless this line carries it on.
		if not block.is_empty() and (stripped.is_empty() or is_item or stripped.begins_with("#") or stripped.begins_with("|") or (in_item and not continues_item)):
			var indent := "[indent][indent]" if nested else "[indent]"
			out.append(indent + " ".join(block) + indent.replace("[", "[/") if in_item else " ".join(block) + "\n")
			block.clear()
		if not stripped.begins_with("|") and not table.is_empty():
			out.append(table_bbcode(table))
			table.clear()
		if stripped.is_empty():
			if in_item:
				out.append("")
			in_item = false
		elif stripped.begins_with("|"):
			if not stripped.begins_with("|-"):
				var cells := Array(stripped.trim_prefix("|").trim_suffix("|").split("|"))
				table.append(PackedStringArray(cells.map(func(cell: String): return inline(cell.strip_edges()))))
		elif stripped.begins_with("#"):
			var level := stripped.length() - stripped.lstrip("#").length()
			var size: int = [0, 26, 21, 17][mini(level, 3)]
			out.append("[font_size=%d][b]%s[/b][/font_size]" % [size, inline(stripped.lstrip("#").strip_edges())])
		elif is_item:
			in_item = true
			nested = line.begins_with(" ")
			var marker := "•" if stripped.begins_with("- ") else stripped.get_slice(" ", 0)
			block.append(marker + " " + inline(stripped.substr(stripped.find(" ") + 1)))
		else:
			block.append(inline(stripped))
	return "\n".join(out)


static func is_numbered(line: String) -> bool:
	var number := line.get_slice(" ", 0)
	return number.ends_with(".") and number.trim_suffix(".").is_valid_int()


static func table_bbcode(rows: Array[PackedStringArray]) -> String:
	var bbcode := "[table=%d]" % rows[0].size()
	for row in rows.size():
		for cell in rows[row]:
			var shown: String = "[b]%s[/b]" % cell if row == 0 else cell
			bbcode += "[cell padding=6,3,14,3]%s[/cell]" % shown
	return bbcode + "[/table]\n"


static func inline(markdown: String) -> String:
	var bbcode := markdown.replace("[", "[lb]")
	bbcode = replace_pairs(bbcode, "`", "[color=#9fd0ff][code]", "[/code][/color]")
	bbcode = replace_pairs(bbcode, "**", "[b]", "[/b]")
	bbcode = replace_pairs(bbcode, "*", "[i]", "[/i]")
	return bbcode


# Turns every pair of `mark` into opening and closing tags.
static func replace_pairs(text: String, mark: String, opening: String, closing: String) -> String:
	var parts := text.split(mark)
	var result := parts[0]
	for index in range(1, parts.size()):
		result += (opening if index % 2 == 1 else closing) + parts[index]
	return result
