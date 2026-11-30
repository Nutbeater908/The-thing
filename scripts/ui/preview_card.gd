@tool
extends PanelContainer
signal details_requested(text: String)
@export var part_number: int = 1:
	set(value):
		part_number = value
		if is_node_ready(): refresh()
func _ready() -> void:
	refresh()
	if not Engine.is_editor_hint():
		%Details.pressed.connect(func(): details_requested.emit(details_text()))
func details_text() -> String:
	return "[细分类别] 部件占位 %02d\n费用 —\n属性 A — / B —\n部件简介占位，无真实数据。" % part_number
func refresh() -> void:
	%Title.text = "[类] 部件占位 %02d" % part_number
	tooltip_text = details_text()
