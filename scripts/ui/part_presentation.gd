extends RefCounted
## Read-only presentation shared by cards, tooltips and details. No gameplay calculations.
static func category_name(value: int) -> String:
	return ["机架", "核心", "运动", "作业", "辅助", "工具"][clampi(value, 0, 5)]

static func subtype(part: PartData) -> String:
	return part.subtype_name.strip_edges() if not part.subtype_name.strip_edges().is_empty() else category_name(part.category)

static func introduction(part: PartData) -> String:
	return part.description.strip_edges() if not part.description.strip_edges().is_empty() else "部件简介未配置"

static func compact_attributes(part: PartData) -> String:
	return "质量 %.1f | 供能 %+.1f" % [part.mass, part.power]

static func details(part: PartData, include_sockets := true) -> String:
	var lines := PackedStringArray([
		"类别：%s / %s" % [category_name(part.category), subtype(part)],
		"质量：%.1f（当前数据单位）" % part.mass,
		"部件最大耐久：%.0f（非玩家生命）" % part.max_hp,
		"供能：%+.1f（正数输出，负数消耗）" % part.power,
		"尺寸：%.0f × %.0f px" % [part.size.x, part.size.y],
		"费用：占位，未启用经济扣费"
	])
	if part.is_root: lines.append("结构角色：机身根部件")
	if part.is_control_source: lines.append("结构角色：控制源")
	if part.category == PartData.Category.LOCOMOTION:
		var speed := "%.0f px/s" % part.ground_speed_limit if part.ground_speed_limit >= 0.0 else "沿用场景"
		var acceleration := "%.0f px/s²" % part.ground_acceleration if part.ground_acceleration >= 0.0 else "沿用场景"
		lines.append("地面最高速度：%s" % speed)
		lines.append("地面加速度：%s" % acceleration)
	if part.air_mobility != null:
		lines.append("空中模块：加速度 %.0f / 速度上限 %.0f / 支持质量 %.1f" % [part.air_mobility.acceleration, part.air_mobility.speed_limit, part.air_mobility.supported_mass])
		lines.append("空中能力需满足整机供能与负载，重复安装不叠加")
	if part.is_tool_part():
		lines.append("工具定义：伤害 %.1f / 触及 %.1f px" % [part.damage, part.reach])
		lines.append("以上是部件定义，不等于当前试射武器性能")
	if include_sockets:
		if part.anchor != null:
			lines.append("安装锚点：%s / 朝向 %s" % [socket_kind(part.anchor.kind), str(part.anchor.dir)])
		lines.append("子接口：%d" % part.sockets.size())
		for socket in part.sockets:
			lines.append("  %s · %s · 朝向 %s" % [str(socket.uid), socket_kind(socket.kind), str(socket.dir)])
	lines.append("简介：" + introduction(part))
	return "\n".join(lines)

static func socket_kind(value: int) -> String:
	return "工具口" if value == SocketData.Kind.TOOL else "结构口"
