extends PanelContainer
signal chosen(part: PartData)
signal details_requested(part: PartData)
var part: PartData
func setup(data: PartData) -> void:
	part = data
	%Title.text = "[%s] %s" % [category_name(data.category), data.display_name]
	%Title.tooltip_text = data.display_name
	%Cost.text = "费用 —"
	%Cost.tooltip_text = "费用占位，未接入经济系统"
	var tex: Texture2D = data.texture
	if tex == null and not data.segment_textures.is_empty(): tex = data.segment_textures[0]
	%Preview.texture = tex
	%PreviewPlaceholder.visible = tex == null
	%Attributes.text = "质量 %.1f  |  供能 %+.1f" % [data.mass, data.power]
	%Description.text = "部件简介未配置"
	tooltip_text = "%s\n质量 %.1f / 耐久 %.0f / 供能 %+.1f\n费用占位，简介未配置" % [data.display_name, data.mass, data.max_hp, data.power]
	%Choose.pressed.connect(func(): chosen.emit(part))
	%Details.pressed.connect(func(): details_requested.emit(part))
static func category_name(value: int) -> String:
	return ["机架", "核心", "运动", "作业", "辅助", "工具"][clampi(value,0,5)]
