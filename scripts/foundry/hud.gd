extends Control

const INK := Color("0b1119")
const MUTE := Color("a3b6ba")
const PAPER := Color("f2f0dd")
const GOLD := Color("ffb85c")
const JADE := Color("77ebd2")
const ALERT := Color("ff7055")
const LABELS := {"scan":"扫描箱", "cache":"物资箱", "shop":"现场整备", "perk":"强化终端", "exit":"撤离"}
const TITLES := {
	"pause":"任务暂停", "briefing":"灰炉转运站", "loss":"机体失联", "clear":"撤离完成",
	"shop":"现场整备", "repair_bag":"更换部件", "bag":"现场改装", "exchange":"部件兑换",
	"perk":"选择一项强化", "scan":"锁定回收样本"
}
var mission: Node2D
var buttons: Array[Dictionary] = []
var body := SystemFont.new()
var bold := SystemFont.new()
var digits := SystemFont.new()
var selection := 0
var previous_mouse := Vector2.ZERO


func _ready() -> void:
	body.font_names = PackedStringArray(["Microsoft YaHei UI", "Noto Sans CJK SC", "PingFang SC", "sans-serif"])
	bold.font_names = body.font_names
	bold.font_weight = 750
	digits.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Arial", "sans-serif"])
	digits.font_weight = 600
	resized.connect(refresh)


func _process(_delta: float) -> void:
	var mouse := get_local_mouse_position()
	if mouse != previous_mouse:
		previous_mouse = mouse
		for i in buttons.size():
			if buttons[i].rect.has_point(mouse):
				selection = i
	queue_redraw()


func _option(action: String, label: String, hint := "", value: Variant = null) -> void:
	buttons.append({"action":action, "label":label, "hint":hint, "value":value, "rect":Rect2()})


func refresh() -> void:
	if mission == null:
		return
	selection = 0
	buttons.clear()
	var inventory = mission.loadout
	match mission.mode:
		"run": return
		"briefing":
			_option("start", "启动机体", "ENTER")
			_option("return", "返回整备站")
		"pause":
			_option("resume", "继续任务", "ESC")
			_option("restart", "重新出击")
			_option("return", "返回整备站")
		"clear", "loss":
			_option("restart", "重新出击")
			_option("return", "返回整备站")
		"shop":
			_option("repair", "修复 40 点耐久", "2 零件")
			_option("exchange", "兑换并安装部件")
			_option("repair_bag", "安装回收部件", "%d / 4" % inventory.bag.size())
			_option("resume", "离开整备站")
		"perk":
			for i in inventory.PERKS.size():
				var p: Array = inventory.PERKS[i]
				_option("perk", p[0], p[1], i)
		"scan", "exchange", "bag", "repair_bag":
			var field: bool = mission.mode in ["bag", "repair_bag"]
			var items: Array = inventory.bag if field else inventory.SLOTS.keys()
			for id in items:
				var name_label: String = PartsLibrary.get_part(id).display_name
				var action := "equip"
				if mission.mode == "exchange":
					action = "buy"
					name_label += "   /   %d 零件" % inventory.PRICES[id]
				elif mission.mode == "scan":
					action = "scan"
				_option(action, name_label, inventory.DESCRIPTIONS[id], id)
			_option("back", "返回", "ESC")
	_layout()


func _layout() -> void:
	var origin := size * 0.5 - Vector2(344, 265)
	var top := 218 if buttons.size() > 2 else 350
	for i in buttons.size():
		buttons[i].rect = Rect2(origin + Vector2(40, top + i * 55), Vector2(608, 48))


func click(at: Vector2) -> void:
	for button in buttons:
		if button.rect.has_point(at):
			mission.choose(button.action, button.value)
			return


func key(code: int) -> void:
	if buttons.is_empty():
		return
	if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		var button := buttons[selection]
		mission.choose(button.action, button.value)
	elif code in [KEY_DOWN, KEY_S, KEY_UP, KEY_W]:
		selection = wrapi(selection + (1 if code in [KEY_DOWN, KEY_S] else -1), 0, buttons.size())
		mission.mix.cue("select", -18)
	elif code == KEY_TAB and mission.mode == "bag":
		mission.close_menu()


func _text(at: Vector2, value: String, px: int, color: Color, font: Font = body, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(font, at, value, align, w, px, color)


func _plate(box: Rect2, fill: Color, accent: Color) -> void:
	draw_rect(box, fill)
	draw_rect(box, Color("e0e7df28"), false)
	draw_rect(Rect2(box.position, Vector2(3, box.size.y)), accent)


func _draw() -> void:
	if mission == null:
		return
	for i in 35:
		draw_rect(Rect2(0, i * 4, size.x, 4), Color(INK, 0.46 * (1.0 - i / 35.0)))
		draw_rect(Rect2(0, size.y - i * 5 - 5, size.x, 5), Color(INK, 0.71 * (1.0 - i / 35.0)))
	if mission.mode == "run":
		_field()
	else:
		_modal()
	if mission.message_time > 0:
		var width := body.get_string_size(mission.message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 52
		var p := Vector2((size.x - width) / 2, size.y - 86)
		_plate(Rect2(p, Vector2(width, 38)), Color(INK, 0.94), JADE)
		_text(p + Vector2(0, 25), mission.message, 16, PAPER, body, HORIZONTAL_ALIGNMENT_CENTER, width)


func _modal() -> void:
	var m: String = mission.mode
	var origin := size * 0.5 - Vector2(344, 265)
	var tint := ALERT if m == "loss" else GOLD
	if m == "clear":
		tint = JADE
	draw_rect(Rect2(Vector2.ZERO, size), Color("060e18", 0.54))
	draw_set_transform(origin)
	_plate(Rect2(0, 0, 688, 530), Color("0c151ef7"), tint)
	for i in 20:
		draw_line(Vector2(526 + i * 6, 48), Vector2(535 + i * 6, 28), Color(tint, 0.36), 2)
	_text(Vector2(41, 46), "THE THING     /     FOUNDRY     07", 17, tint, digits)
	_text(Vector2(38, 107), TITLES.get(m, ""), 42, PAPER, bold)
	draw_line(Vector2(40, 129), Vector2(648, 129), Color("3d4a50"), 1)
	var info := "耐久 %d / 100     ·     回收零件 %d     ·     携带 %d / 4" % [ceili(mission.player.hp), mission.loadout.scrap, mission.loadout.bag.size()]
	var sub := "安装后的部件仅在本局生效"
	match m:
		"briefing":
			info = "沿转运线清除威胁，击毁炉心守卫，在东侧终端撤离。"
			sub = "已借用缺少的基础部件，本局可直接出击。" if mission.loadout.borrowed else "当前装配已就绪。途中可替换回收的部件。"
			_text(Vector2(40, 249), "A / D   移动      空格   跳跃      鼠标左键   开火      R   补弹", 16, PAPER)
			_text(Vector2(40, 280), "E   交互      Tab   改装      Shift   观察      Esc   暂停", 16, PAPER)
		"pause":
			sub = "A / D 移动    空格 跳跃    左键 开火    R 补弹    E 交互    Tab 改装"
		"perk":
			sub = "本次任务持续生效"
		"scan":
			sub = "指定下一次回收的部件，重复或超出容量的部件会自动拆解。"
		"loss", "clear":
			info = "作战时长 %02d:%02d      击毁 %d      命中率 %.0f%%" % [int(mission.elapsed / 60), int(mission.elapsed) % 60, mission.kills, 100.0 * mission.combat.hits / maxi(1, mission.combat.shots)]
			sub = "抵达  " + mission.district.SECTORS[mission.sector] + "    /    剩余零件 %d" % mission.loadout.scrap
		"bag", "repair_bag":
			if mission.loadout.bag.is_empty():
				sub = "货架空置。靠近残骸按 E 回收部件。"
	_text(Vector2(40, 162), info, 18, PAPER)
	_text(Vector2(40, 193), sub, 15, MUTE)
	_text(Vector2(40, 506), "↑ ↓   选择      Enter   确认      Esc   返回", 13, MUTE)
	draw_set_transform(Vector2.ZERO)
	for i in buttons.size():
		var item := buttons[i]
		var box: Rect2 = item.rect
		var active := i == selection
		draw_rect(box, tint if active else Color("22303a"))
		_text(box.position + Vector2(16, 31), item.label, 17, INK if active else PAPER, bold)
		_text(box.position + Vector2(0, 30), item.hint, 14, INK if active else MUTE, body, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 17)


func _field() -> void:
	var player: CharacterBody2D = mission.player
	var map = mission.district
	var sector: int = mission.sector
	var loadout = mission.loadout
	var combat = mission.combat
	var hp := clampf(player.hp / player.max_hp, 0.0, 1.0)
	var accent := JADE if hp > 0.3 else ALERT
	_plate(Rect2(32, 29, 268, 82), Color(INK, 0.87), accent)
	_text(Vector2(49, 60), "机体耐久", 15, PAPER, bold)
	_text(Vector2(226, 62), "%03d" % ceili(player.hp), 26, accent, digits)
	for i in 20:
		draw_rect(Rect2(50 + i * 11.6, 73, 9, 8), accent if i < hp * 20 else Color("33434a"))
	_text(Vector2(50, 101), "减伤 %d%%      零件 %02d      携带 %d / 4" % [roundi(loadout.reduction * 100), loadout.scrap, loadout.bag.size()], 13, MUTE)
	var x := size.x - 327
	_plate(Rect2(x, 29, 294, 82), Color(INK, 0.86), GOLD)
	_text(Vector2(x + 16, 59), "0%d    /    %s" % [sector + 1, map.SECTORS[sector]], 18, PAPER, bold)
	for i in 6:
		draw_rect(Rect2(x + 17 + 44 * i, 69, 39, 3), GOLD if i <= sector else Color("455158"))
	var task := "清除威胁   × %02d" % mission.remaining
	if mission.remaining == 0:
		task = "向右推进   ›"
		if sector == 3:
			task = "现场整备 · 选择强化"
		if sector == 5:
			task = "抵达东侧终端撤离"
	_text(Vector2(x + 16, 97), task, 15, GOLD)
	var bottom := size.y - 43
	_text(Vector2(34, bottom), "TAB   改装     /     E   回收     /     ESC   暂停", 14, PAPER)
	_text(Vector2(size.x - 272, bottom - 39), "T-R75     /     AUTO", 16, MUTE, digits)
	_text(Vector2(size.x - 272, bottom + 4), "%02d" % combat.rounds, 45, GOLD if combat.rounds < 6 else PAPER, digits)
	_text(Vector2(size.x - 207, bottom), "/   %03d" % combat.reserve, 22, MUTE, digits)
	if combat.reload_time > 0:
		_text(Vector2(size.x - 122, bottom), "补弹 %.1f" % combat.reload_time, 15, GOLD)
	elif combat.rounds < combat.capacity:
		_text(Vector2(size.x - 115, bottom), "R  补弹", 15, MUTE)
	var world_to_screen := mission.get_viewport().get_canvas_transform()
	for u in mission.units.get_children():
		if u.sector != sector:
			continue
		var point: Vector2 = world_to_screen * u.position
		if u.dead:
			if not u.salvaged:
				_marker(point + Vector2(0,-39), "", GOLD)
		elif point.x < 20 or point.x > size.x - 20:
			var side := -1 if point.x < 20 else 1
			var start := Vector2(20 if side < 0 else size.x - 20, clampf(point.y, 160, bottom - 100))
			draw_colored_polygon(PackedVector2Array([start + Vector2(side * 9,0),start + Vector2(-side * 4,-7),start + Vector2(-side * 4,7)]), ALERT)
	for pos in map.markers:
		var pt: Vector2 = world_to_screen * Vector2(pos, -225)
		if pt.x > 20 and pt.x < size.x - 20 and pos != mission.marker:
			_marker(pt, LABELS[map.markers[pos]], JADE)
	if mission.marker != 0 or mission.nearest != null:
		var label := "回收残骸"
		if mission.marker != 0:
			label = LABELS[map.markers[mission.marker]]
		_plate(Rect2(size.x * 0.5 - 94, bottom - 95, 188, 40), Color(INK, 0.88), JADE)
		_text(Vector2(size.x * 0.5 - 94, bottom - 68), "[ E ]    " + label, 17, JADE, bold, HORIZONTAL_ALIGNMENT_CENTER, 188)
	if sector == 5 and mission.boss.aware and not mission.boss.dead:
		_plate(Rect2(size.x / 2 - 176, 29, 352, 57), Color(INK, 0.85), ALERT)
		var phase := "过载" if mission.boss.overloaded else "运行中"
		if mission.boss.ground_wave and mission.boss.charge > 0:
			phase = "地面脉冲    ↑  跳跃"
		_text(Vector2(size.x / 2 - 155, 55), "炉心守卫    /    " + phase, 16, PAPER, bold)
		draw_rect(Rect2(size.x / 2 - 155, 65, 312 * mission.boss.hull / mission.boss.HULL[3], 6), ALERT)
	elif mission.banner_time > 0 and sector == 0:
		var ink := Color(PAPER, minf(1.0, mission.banner_time * 1.85))
		_text(Vector2(0, 58), "F O U N D R Y     /     0 7", 18, ink, digits, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if mission.hurt_time > 0:
		for i in 32:
			var edge := float(i * 4) if mission.hit_side < 0 else size.x - i * 4.0 - 4
			draw_rect(Rect2(edge, 0, 4, size.y), Color(ALERT, mission.hurt_time * (1.0 - i / 32.0)))
	var cursor := get_local_mouse_position()
	for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(cursor + axis * 5, cursor + axis * 14, INK, 4)
		draw_line(cursor + axis * 5, cursor + axis * 14, PAPER, 1.7)
		if mission.hit_flash > 0:
			var diag: Vector2 = axis.rotated(PI * 0.25)
			draw_line(cursor + diag * 6, cursor + diag * 16, GOLD, 3)
	draw_circle(cursor, 2, GOLD)


func _marker(point: Vector2, label: String, color: Color) -> void:
	draw_circle(point, 8, INK)
	draw_rect(Rect2(point - Vector2.ONE * 3, Vector2.ONE * 6), color)
	if label != "":
		draw_rect(Rect2(point + Vector2(-49, -40), Vector2(98, 26)), Color(INK, 0.91))
		_text(point + Vector2(-49, -21), label, 14, color, bold, HORIZONTAL_ALIGNMENT_CENTER, 98)
