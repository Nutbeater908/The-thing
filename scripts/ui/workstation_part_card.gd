extends PanelContainer
const Presentation = preload("res://scripts/ui/part_presentation.gd")
signal chosen(part: PartData)
signal details_requested(part: PartData)
var part: PartData
func setup(data: PartData, palette: AssemblyPalette = null) -> void:
	part = data
	%Title.text = "[%s] %s" % [Presentation.subtype(data), data.display_name]
	%SubtypeIcon.texture = data.subtype_icon
	%SubtypeIcon.visible = data.subtype_icon != null
	%Title.tooltip_text = data.display_name
	%Cost.text = "费用 —"
	%Cost.tooltip_text = "费用占位，未接入经济系统"
	set_palette(palette)
	%Attributes.text = Presentation.compact_attributes(data)
	%Description.text = Presentation.introduction(data)
	%Description.tooltip_text = Presentation.introduction(data)
	tooltip_text = data.display_name + "\n" + Presentation.details(data, false)
	%Details.pressed.connect(func(): details_requested.emit(part))

func set_palette(palette: AssemblyPalette) -> void:
	%PreviewPlaceholder.visible = not %Preview.set_part(part, palette)


var _click_start := Vector2.ZERO
var _click_pending := false
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_click_start = event.position
			_click_pending = true
		else:
			if _click_pending and event.position.distance_to(_click_start) < 6.0 and part != null:
				chosen.emit(part)
			_click_pending = false
	elif event is InputEventMouseMotion and _click_pending and event.position.distance_to(_click_start) >= 6.0:
		_click_pending = false

static func category_name(value: int) -> String:
	return ["机架", "核心", "运动", "作业", "辅助", "工具"][clampi(value,0,5)]
