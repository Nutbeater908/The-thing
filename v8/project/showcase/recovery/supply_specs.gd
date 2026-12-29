extends RefCounted
## 每行依次为项目、现装、候选、评价。试算只替换一处，包括单条机腿。
const Supply = preload("../career/supply.gd")
const METRES_PER_UNIT = preload("../inspection/model.gd").U
const EMPTY := "—"

static func rows(ledger, index: int, slot: String, id: String) -> Array:
    if index < 0 or index >= ledger.fleet.size() or id not in Supply.slot_ids(slot):
        return []
    var candidate = Supply.find(id)
    if not candidate:
        return []
    var slots: Dictionary = ledger.fleet[index].slots.duplicate()
    var installed = slots.get(slot, "")
    var current = Supply.find(installed) if installed in Supply.slot_ids(slot) else null
    var before := _specs(slot, current)
    var after := _specs(slot, candidate)
    var result := []
    for key in after:
        var old = before.get(key)
        var value = after[key]
        var grade := 0
        if (old is int or old is float) and (value is int or value is float):
            grade = int(signf(float(value) - float(old)))
        result.append([key, _text(old), _text(value), grade])
    var cost: int = ledger.dp_cost(index)
    slots[slot] = id
    var estimate: int = ledger.dp_cost_for_slots(slots)
    # 不能部署时不把零当作低成本。
    var change := signi(cost - estimate) if cost and estimate else 0
    result.append(["部署 DP", str(cost) if cost else EMPTY, str(estimate) if estimate else EMPTY, change])
    return result

static func _text(value) -> String:
    if value == null:
        return EMPTY
    if value is float:return String.num(value,0 if is_equal_approx(value,roundf(value)) else 1)
    return str(value)

static func _specs(slot: String, part) -> Dictionary:
    if not part:
        return {}
    match slot:
        "armor":
            return {"正面 mm": part.front, "侧面 mm": part.side, "后部 mm": part.rear}
        "weapon_l","weapon_r":
            var ammo = part.primary
            if part.is_missile():
                return {"挂弹 枚":2,"制导":"视线指令","300m穿深 mm":ammo.penetration(300.),"射程 m":part.effective_range()}
            return {
                "射速 发/分": part.rpm,
                "炮口穿深 mm": ammo.penetration(0.0) if ammo else null,
                "300m穿深 mm": ammo.penetration(300.0) if ammo else null,
                "射程 m": part.maximum_range,
            }
        "L", "R":
            var drive = part.mobility
            if not drive:
                return {}
            return {
                "前进 m/s": drive.forward, "后退 m/s": drive.reverse,
                "横移 m/s": drive.strafe, "转向 °/s": drive.yaw_speed_deg,
            }
        "cab":
            var plates := 0
            for key in Supply.slot_ids("armor"):
                if Supply.find(key).cabin_id == part.part_id:
                    plates += 1
            var frame = Supply.Catalog.frame
            return {
                "挂位": "R04 × 2",
                "适配武器 种": Supply.slot_ids("weapon_r").size(),
                "主甲 种": plates,
                "适配底架": frame.short_name if frame.socket_family == part.frame_mount.family else null,
            }
        "bed":
            var cab = Supply.Catalog.cabin
            var leg = Supply.Catalog.combat_leg
            var spacing: float = part.left.position.distance_to(part.right.position) * METRES_PER_UNIT
            return {
                "适配机舱": cab.short_name if cab.frame_mount.family == part.socket_family else null,
                "髋距 mm": str(roundi(spacing * 1000.0)),
                "左髋机腿": leg.short_name if Supply.Catalog.matches(leg.part_id, part.left.slot) else null,
                "右髋机腿": leg.short_name if Supply.Catalog.matches(leg.part_id, part.right.slot) else null,
            }
    return {}
