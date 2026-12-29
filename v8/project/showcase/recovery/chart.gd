extends RefCounted
## The survey sheet and the moving pins use the same metre-to-pixel projection.
const Sheet = preload("survey.gd")
const INK = Color("101611")
const IVORY = Color("ecead7")
const PAPER = Color("cecbb3")
const DRIVER = Color("ffd077")
const MARKED = Color("a6f7a4")
const FACTION = {"player": Color("97cea3"), "ally": Color("95c2da"), "enemy": Color("ed9070")}

static func paint(c) -> void:
    var area: Rect2 = c._region
    if not area.has_area():
        return
    _glass(c, area)
    _legend(c, area)
    # 先画引线，避免另一具残骸的引线穿过编号。
    for uid in c._pins:
        var target: Vector2 = c._project(c._position(uid))
        var tint: Color = FACTION[c.battle.op.roster[uid].owner]
        _leader(c, target, c._pins[uid], tint, c._hover == uid)
    var driver: int = c.battle.cleanup_id
    if c.battle.units.has(driver):
        var rig = c.battle.units[driver].node
        var pos: Vector2 = c._project(rig.position)
        if area.has_point(pos):
            _driver(c, pos, rig.heading, 1.0)
    for uid in c._pins:
        if uid != c._hover:
            _plate(c, uid, false)
    if c._pins.has(c._hover):
        _plate(c, c._hover, true)

static func _glass(c, r: Rect2) -> void:
    var a := r.position
    var b := r.end
    var step := r.size / 8.0
    c.draw_rect(r.grow(7), Color("121510"))
    c.draw_rect(r.grow(6), Color("777b6a"), false)
    Sheet.draw(c,r)
    for inset in 14:
        c.draw_rect(r.grow(-inset), Color(0, 0, 0, (14 - inset) * 0.005), false)
    var grid := Color("25445a42")
    var cross := Color("14384b8a")
    for i in 8:
        var cell: Vector2 = a + step * i
        var center := cell + step * 0.5
        c._txt(Vector2(center.x, a.y - 13), String.chr(65 + i), 16, PAPER, 1, true)
        for x in [a.x - 16, b.x + 16]:
            c._txt(Vector2(x, center.y + 5), str(i + 1), 14, PAPER, 1, true)
        if i == 0:
            continue
        c.draw_line(Vector2(cell.x, a.y), Vector2(cell.x, b.y), grid)
        c.draw_line(Vector2(a.x, cell.y), Vector2(b.x, cell.y), grid)
        for j in range(1, 8):
            var p := Vector2(cell.x, a.y + j * step.y)
            c.draw_line(p - Vector2(4, 0), p + Vector2(4, 0), cross)
            c.draw_line(p - Vector2(0, 4), p + Vector2(0, 4), cross)
    # 每列 20 米，每行 22 米，分划仅沿横轴按 5 米刻度。
    for i in 33:
        var tick := Vector2(a.x + step.x * i * 0.25, a.y)
        c.draw_line(tick, tick + Vector2(0, 10 if i % 4 == 0 else 5), Sheet.BLUE)
    for i in 4:
        var dx := 1 if i % 2 == 0 else -1
        var dy := 1 if i < 2 else -1
        var corner := Vector2(a.x if dx > 0 else b.x, a.y if dy > 0 else b.y)
        var elbow := corner + Vector2(dx, dy) * 14
        _stroke(c, PackedVector2Array([elbow + Vector2(dx * 20, 0), elbow, elbow + Vector2(0, dy * 20)]), IVORY, 1.7)
    var north := Vector2(b.x - 101, a.y + 41)
    c.draw_circle(north+Vector2(0,5),20,Sheet.CREAM)
    c.draw_circle(north+Vector2(0,5),20,Sheet.BLUE,false,1.4,true)
    c._txt(north - Vector2(0, 19), "N", 14, Sheet.BLUE, 1, true)
    north.y-=10
    c.draw_line(north, north + Vector2(0, 30), Sheet.BLUE, 1.4)
    var arrow := PackedVector2Array([north, north + Vector2(9, 24), north + Vector2(0, 19), north + Vector2(-9, 24)])
    c.draw_colored_polygon(arrow, Sheet.RED)
    c.draw_colored_polygon(PackedVector2Array([north, arrow[1], arrow[2]]), Sheet.BLUE)

static func _legend(c, r: Rect2) -> void:
    var y: float = r.end.y + (c._chart.end.y - r.end.y) * 0.5
    var length := r.size.x / 8.0
    var scale_start := Vector2(r.end.x - length - 45, y)
    var gap := (scale_start.x - r.position.x - 12) / 5.0
    var labels := ["驾驶机", "本队", "友军", "敌军", "已登记"]
    var colors := [DRIVER, FACTION.player, FACTION.ally, FACTION.enemy, MARKED]
    for i in labels.size():
        var p := Vector2(r.position.x + 12 + i * gap, y)
        if i == 0:
            _driver(c, p, -PI * 0.5, 0.58)
        elif i == 4:
            _check(c, p, MARKED)
        else:
            c.draw_rect(Rect2(p - Vector2(9, 7), Vector2(18, 14)), INK)
            c.draw_rect(Rect2(p - Vector2(8, 6), Vector2(16, 12)), colors[i])
            c.draw_circle(p - Vector2(4, 0), 1.6, INK, true, -1, true)
        c._txt(p + Vector2(15, 5), labels[i], 14, PAPER)
    c.draw_rect(Rect2(scale_start - Vector2(1, 3), Vector2(length + 2, 6)), IVORY)
    for i in [1, 3]:
        c.draw_rect(Rect2(scale_start + Vector2(i * length * 0.25, -2), Vector2(length * 0.25, 4)), INK)
    c._txt(Vector2(r.end.x, y + 5), "20 m", 15, IVORY, 2, true)

static func _driver(c, p: Vector2, heading: float, factor: float) -> void:
    c.draw_circle(p, 16 * factor, INK, true, -1, true)
    c.draw_circle(p, 13.6 * factor, DRIVER, false, 1.6, true)
    var tip := Vector2.from_angle(heading) * factor
    var right := Vector2(-tip.y, tip.x)
    c.draw_colored_polygon(PackedVector2Array([
        p + tip * 10, p - tip * 7 + right * 8, p - tip * 4, p - tip * 7 - right * 8
    ]), DRIVER)

static func _stroke(c, points: PackedVector2Array, tint: Color, width: float) -> void:
    c.draw_polyline(points, INK, width + 2.6, true)
    c.draw_polyline(points, tint, width, true)

static func _check(c, p: Vector2, tint: Color) -> void:
    _stroke(c, PackedVector2Array([p + Vector2(-6, 0), p + Vector2(-2, 4), p + Vector2(6, -5)]), tint, 2.6)

static func _leader(c, p: Vector2, tag: Vector2, tint: Color, hot: bool) -> void:
    var color := IVORY if hot else tint
    _stroke(c, PackedVector2Array([p, tag]), color, 2.3 if hot else 1.4)
    c.draw_circle(p, 8.5, INK, true, -1, true)
    for s in [-1, 1]:
        var d := Vector2(4, s * 4)
        c.draw_line(p - d, p + d, color, 2.2, true)
    if hot:
        c.draw_circle(p, 10.5, IVORY, false, 1.6, true)

static func _plate(c, uid: int, hot: bool) -> void:
    var p: Vector2 = c._pins[uid].round()
    var done: bool = c._tags.has(uid)
    var tint: Color = FACTION[c.battle.op.roster[uid].owner]
    var label: String = "%02d" % (c._manifest.find(uid) + 1)
    var path := PackedVector2Array([
        p + Vector2(-25, -8), p + Vector2(-17, -16), p + Vector2(25, -16),
        p + Vector2(25, 16), p + Vector2(-17, 16), p + Vector2(-25, 8)
    ])
    var shadow:=PackedVector2Array()
    for v in path:shadow.append(v+Vector2(2,3))
    c.draw_colored_polygon(shadow, Color("18150e52"))
    c.draw_colored_polygon(path, INK if done else tint)
    path.append(path[0])
    if hot:
        c.draw_polyline(path, INK, 10, true)
        c.draw_polyline(path, IVORY, 7, true)
    c.draw_polyline(path, INK, 4, true)
    c.draw_polyline(path, tint, 1.4, true)
    if done:
        c._txt(p + Vector2(-7, 6), label, 18, tint, 1, true)
        _check(c, p + Vector2(13, 0), MARKED)
    else:
        c.draw_circle(p - Vector2(16, 0), 3.4, INK, true, -1, true)
        c._txt(p + Vector2(4, 7), label, 22, INK, 1, true)
