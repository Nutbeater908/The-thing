extends Control
## Fixed UI lives in scenes; this controller only connects interactions. No save I/O.
@onready var lists: VBoxContainer = %Lists
@onready var grids: GridContainer = %Grids
@onready var search: LineEdit = %Search
@onready var order: OptionButton = %Order
var mode_grid := false
var zoom_value := 100
var entries: Array[int] = []

func _ready() -> void:
	%ListMode.pressed.connect(func(): set_grid(false))
	%GridMode.pressed.connect(func(): set_grid(true))
	%Density.item_selected.connect(func(i: int): grids.columns = %Density.get_item_id(i); set_grid(true))
	search.text_changed.connect(func(_text: String): refresh_cards())
	order.item_selected.connect(func(_i: int): refresh_cards())
	for category in ["A", "B", "C", "D"]:
		var tab := get_node("%Tab" + category) as Button
		tab.pressed.connect(func():
			%Category.text = "部件大类 " + category
			for other in ["A", "B", "C", "D"]:
				(get_node("%Tab" + other) as Button).button_pressed = other == category
		)
	for container in [lists, grids]:
		for card in container.get_children(): card.details_requested.connect(show_details)
	%Save.pressed.connect(func(): show_config("保存配置"))
	%Load.pressed.connect(func(): show_config("载入配置"))
	%QuickSave.pressed.connect(func(): %Info.text = "快速保存预览 · 未写档")
	%Clear.pressed.connect(func(): show_details("清空配置确认占位，不会修改真实装配。"))
	%Undo.pressed.connect(func(): %Info.text = "撤销占位 · 未修改装配")
	%Redo.pressed.connect(func(): %Info.text = "重做占位 · 未修改装配")
	%ZoomOut.pressed.connect(func(): change_zoom(-10))
	%ZoomIn.pressed.connect(func(): change_zoom(10))
	refresh_cards()

func set_grid(value: bool) -> void:
	mode_grid = value
	lists.visible = not value
	grids.visible = value
	refresh_cards()

func refresh_cards() -> void:
	entries.clear()
	for container in [lists, grids]:
		var children: Array[Node] = container.get_children()
		children.sort_custom(func(a: Node, b: Node): return a.part_number < b.part_number if order.selected == 0 else a.part_number > b.part_number)
		for i in children.size():
			var card: Control = children[i]
			container.move_child(card, i)
			var title := "部件占位 %02d" % card.part_number
			card.visible = search.text.is_empty() or title.contains(search.text)
			if container == lists and card.visible: entries.append(card.part_number)

func change_zoom(amount: int) -> void:
	zoom_value = clampi(zoom_value + amount, 40, 300)
	%ZoomValue.text = "%d%%" % zoom_value
	%Info.text = "仅缩放数值占位"

func show_config(title: String) -> void:
	%ConfigurationDialog.title = title
	%ConfigurationDialog.get_node("Body/Name").text = %ConfigName.text
	%ConfigurationDialog.popup_centered(Vector2i(500, 300))

func show_details(text: String) -> void:
	%DetailsDialog.dialog_text = text
	%DetailsDialog.popup_centered(Vector2i(460, 260))
