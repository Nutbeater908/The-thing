extends RefCounted
## The depot only stocks parts supported by the live chassis.
const Catalog=preload("res://parts/catalog.tres")
const MOUNTS=["weapon_l","weapon_r"]
const SLOTS=["cab","bed","L","R","weapon_l","weapon_r","armor"]
const LABELS={"cab":"机舱","bed":"底架","L":"左腿","R":"右腿","weapon_l":"左挂","weapon_r":"右挂","armor":"机舱主甲"}

static func slot_ids(slot:String)->Array:
    match slot:
        "cab":return [Catalog.cabin.part_id]
        "bed":return [Catalog.frame.part_id]
        "L","R":return [Catalog.combat_leg.part_id]
        "weapon_l","weapon_r":return Catalog.weapon_ids(slot)
        "armor":
            var ids_armor:=[Catalog.original.part_id,Catalog.reinforced.part_id]
            for part in Catalog.extra_armor:ids_armor.append(part.part_id)
            return ids_armor
    return []

static func ids()->Array:
    var list:=[]
    for slot in SLOTS:
        for key in slot_ids(slot):
            if key not in list:list.append(key)
    return list

static func find(id:String):
    return Catalog.find(id) if id!="" else null
