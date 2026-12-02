extends PanelContainer

const Format = preload("res://dialogue/format.gd")

@onready var _scroll: ScrollContainer = $Layout/Scroll
@onready var _entries: VBoxContainer = $Layout/Scroll/Entries
@onready var _close: Button = $Layout/Close


func open(entries: Array) -> void:
	for child in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	for entry: Dictionary in entries:
		var text := tr(entry["text_key"])
		var substitutions: Dictionary = entry["substitutions"]
		var row := Label.new()
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.text = Format.render(text, substitutions)
		var name_key: String = entry["name_key"]
		if not name_key.is_empty():
			row.text = "%s · %s" % [tr(name_key), row.text]
		_entries.add_child(row)
	show()
	_close.grab_focus()
	_scroll.scroll_vertical = 0
