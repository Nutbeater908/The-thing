@tool
extends VBoxContainer
@export var heading := "属性分组":
	set(value):
		heading = value
		if is_node_ready(): refresh()
@export var opened := true:
	set(value):
		opened = value
		if is_node_ready(): refresh()
@export var lines := PackedStringArray():
	set(value):
		lines = value
		if is_node_ready(): refresh()
func _ready() -> void:
	refresh()
	if not Engine.is_editor_hint():
		$Header.pressed.connect(func(): opened = not opened)
func refresh() -> void:
	$Header.text = ("▼ " if opened else "▶ ") + heading
	$Content.visible = opened
	for i in $Content.get_child_count():
		var row := $Content.get_child(i) as Label
		row.visible = i < lines.size()
		if i < lines.size():
			row.text = lines[i]
			row.tooltip_text = lines[i]
