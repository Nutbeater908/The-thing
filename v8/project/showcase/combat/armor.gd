extends RefCounted
# X forward, Y up, Z right, metres in the rig's armor_frame() at impact.
const Catalog=preload("res://parts/catalog.tres")
var equipped
var build
const Interior=preload("interior.gd")
const HeatJet=preload("heat_jet.gd")
const Fragments=preload("fragments.gd")
var cfg:Dictionary
var slots:Array=[]
var art:Dictionary
var hulls:Array=[]
var damage:Dictionary={}
var reserve:float
# Chambered rounds are independent even when both mounts share a damaged magazine.
var chambers:Dictionary={}
# The two visible stores are independent of the internal belt. Bits 0 / 1 are
# upper / lower. This dictionary stays with the target through pilot handovers.
var stores:Dictionary={}
var pod_rounds:Dictionary={}
var store_parts:Dictionary={}
var loaded:bool:
    get:return chambers.values().has(true)
    set(value):
        for side in chambers:chambers[side]=value
var last:Dictionary={}
var last_age:=100.

var reinforced:bool

func _init(resolved):
    build=resolved
    equipped=build.weapon
    cfg=build.damage_config()
    # OPT remains the single inventory part. The two mirrors have independent
    # meshes, damage and resistance, with a combined availability check.
    var optical:Dictionary=cfg.modules.OPT
    cfg.mm.optic=optical.drag
    cfg.mm.optic_spent=optical.get("spent_drag",optical.drag)
    for id in Interior.OPTICS:
        var part:Dictionary=optical.duplicate()
        part.label=Interior.OPTICS[id]
        part.title=part.label
        cfg.modules[id]=part
    reinforced=build.reinforced
    for side in build.weapons:
        if build.weapons[side].is_pod():
            var suffix:="_L" if side=="L" else ""
            var prefix_pod:="左" if side=="L" else "右"
            for key in ["GUN","BELT"]:
                var unit:Dictionary=cfg.modules[key+suffix]
                unit.label=prefix_pod+("低压炮" if key=="GUN" else "转鼓")
                unit.title=unit.label
                unit.description="独立弹舱，不占用车内弹链"
            continue
        if not build.weapons[side].is_missile():continue
        var mount_id:="GUN_L" if side=="L" else "GUN"
        var prefix:="左" if side=="L" else "右"
        cfg.modules[mount_id].label=prefix+"发射架"
        cfg.modules[mount_id].title=prefix+"双联发射架"
        for index in 2:
            var part:=mount_id+"_M"+str(index)
            var tag:=prefix+("上弹" if index==0 else "下弹")
            store_parts[part]=[side,1<<index]
            cfg.modules[part]={"label":tag,"title":tag,"points":1,"drag":0.,"description":"外置挂弹"}
    for p in cfg.plates:p.n=vec(p.n)
    var first:=0
    for stop in cfg.ends:
        hulls.append(cfg.plates.slice(first,int(stop)))
        first=int(stop)
    art=Interior.bank(cfg)
    slots=Interior.groups(cfg)
    if not cfg.modules.has("MAG"):
        slots=slots.filter(func(s):return s.id not in ["MAG","FEED","TRANSFER"])
    reset()

func clean_copy():
    return new(build)

static func vec(a:Array)->Vector3:
    return Vector3(a[0],a[1],a[2])

func reset():
    damage.clear()
    last={}
    last_age=100.
    reserve=cfg.emergency_seconds
    chambers.clear()
    stores.clear()
    pod_rounds.clear()
    for side in build.weapons:
        chambers[side]=true
        if build.weapons[side].is_missile():stores[side]=3
        if build.weapons[side].is_pod():pod_rounds[side]=build.weapons[side].round_count

func broken(id:String)->bool:
    if id=="OPT" and broken("OPT_UP") and broken("OPT_LOW"):return true
    return cfg.modules.has(id) and damage.get(id,0)>=cfg.modules[id].points

func optic_mm(id:String)->float:
    return cfg.mm.optic_spent if broken(id) else cfg.mm.optic

func resistance(id:String)->float:
    return optic_mm(id) if id in Interior.OPTICS else cfg.modules[id].drag

func main_power()->bool:
    return not (broken("FUEL") or broken("ENG") or broken("GEN"))

func powered()->bool:
    return not broken("BUS") and (main_power() or (not broken("BAT") and reserve>0.))

func feed(side:String="")->bool:
    if side=="":return feed("R") or feed("L")
    if pod_rounds.has(side):return pod_rounds[side]>0 and not broken("BELT_L" if side=="L" else "BELT")
    if stores.has(side):return stores[side]!=0
    return chambers.has(side) and not (broken("FEED") or broken("MAG") or broken("BELT_L" if side=="L" else "BELT"))

func can_fire(side:String="")->bool:
    if side=="":return can_fire("R") or can_fire("L")
    if not chambers.has(side) or broken("HUMAN") or not powered() or broken("GUN_L" if side=="L" else "GUN"):return false
    if pod_rounds.has(side):return chambers[side] and pod_rounds[side]>0
    if stores.has(side):return stores[side]!=0 and not broken("OPT")
    return chambers[side] or feed(side)

func discharge(side:String=""):
    if side=="":side="R" if can_fire("R") else "L"
    if not can_fire(side):return
    if pod_rounds.has(side):
        pod_rounds[side]-=1
        chambers[side]=false
        return
    if stores.has(side):
        stores[side]=int(stores[side]) & (int(stores[side])-1)
    chambers[side]=feed(side)

func can_move()->bool:
    return not broken("HUMAN") and powered() and not (broken("L") and broken("R"))

func inactive()->bool:
    if can_move() or can_fire():return false
    # A stationary unit reloading a sound pod still has a live weapon.
    if powered() and not broken("HUMAN"):
        for side in pod_rounds:
            if feed(side) and not broken("GUN_L" if side=="L" else "GUN"):return false
    return true

func reason()->String:
    if broken("HUMAN"):return "驾驶员失能"
    if broken("BUS"):return "配电中断"
    if not powered():return "动力耗尽"
    if inactive():return "机动与火力丧失"
    if not equipped:return "挂架空置"
    if not stores.is_empty():
        if broken("OPT"):return "观瞄失效"
        for side in ["L","R"]:
            if not stores.has(side):continue
            var label:="左" if side=="L" else "右"
            if broken("GUN_L" if side=="L" else "GUN"):return label+"发射架失效"
            if stores[side]==0:return label+"架弹尽"
        for part in store_parts:
            if broken(part):return cfg.modules[part].label+"损毁"
    for side in pod_rounds:
        var station:="左" if side=="L" else "右"
        if broken("GUN_L" if side=="L" else "GUN"):return station+"炮失效"
        if pod_rounds[side]==0:return station+"炮弹尽"
        if not feed(side):return station+"转鼓失效"
        if not chambers[side]:return station+"炮装填中"
    if not can_fire():return "机炮失效" if broken("GUN") or broken("GUN_L") else "供弹中断"
    if not can_move():return "双髋停机"
    if chambers.size()==2:
        if not can_fire("L"):return "左炮失效" if broken("GUN_L") else "左炮断供"
        if not can_fire("R"):return "右炮失效" if broken("GUN") else "右炮断供"
        if not feed():return "双炮各余 1 发"
        if not feed("L"):return "左炮余 1 发"
        if not feed("R"):return "右炮余 1 发"
    if not feed():return "断供 · 膛内 1 发"
    if not main_power():return "应急 %.1f 秒"%reserve
    if broken("L") or broken("R"):return "单髋拖行"
    if broken("BAT"):return "缓冲离线"
    if broken("RAD"):return "散热降额"
    if broken("OPT"):return "观瞄失效"
    for id in Interior.OPTICS:
        if broken(id):return Interior.OPTICS[id]+"失效"
    return "系统正常" if damage.is_empty() else "部件受损"

func tick(dt:float):
    last_age+=dt
    if not main_power() and powered():
        reserve=maxf(0.,reserve-dt)
        if reserve<.00001:reserve=0.

func turn_cap(normal:float)->float:
    if not can_move():return 0.
    return minf(normal,deg_to_rad(cfg.limp_turn)) if broken("L") or broken("R") else normal

func speed_cap()->float:
    if not can_move():return 0.
    if broken("L") or broken("R") or not main_power():return cfg.limp_speed
    return INF

# Penetration comes from the firing weapon, never the target's loadout.
func penetration(distance:float,proof:bool,weapon=Catalog.player_default)->float:
    if not weapon or distance>weapon.effective_range(proof):return 0.
    return weapon.cartridge(proof).penetration(distance)

# Each convex section is a piece of the same welded hull. Its join
# contributes neither a second plate nor a spurious stop in the X-ray.
func envelope(pos:Vector3,d:Vector3)->Dictionary:
    if hulls.size()==1:return _clip(hulls[0],pos,d)
    var intervals:=[]
    for cell in hulls:
        var region:=_clip(cell,pos,d)
        if not region.is_empty():intervals.append(region)
    if intervals.is_empty():return {}
    intervals.sort_custom(func(a,b):return a.start<b.start)
    var result:Dictionary=intervals[0]
    for i in range(1,intervals.size()):
        if intervals[i].start>result.end+.0001:break
        result.end=maxf(result.end,intervals[i].end)
    return result

func _clip(planes:Array,pos:Vector3,d:Vector3)->Dictionary:
    var begin:=-INF
    var end:=INF
    var plate:Dictionary={}
    for p in planes:
        var denom:=d.dot(p.n)
        var gap:float=p.offset_m-pos.dot(p.n)
        if absf(denom)<.000001:
            if gap<0.:return {}
        elif denom<0.:
            if gap/denom>begin:
                begin=gap/denom
                plate=p
        else:end=minf(end,gap/denom)
    if end<=maxf(begin,0.) or plate.is_empty():return {}
    return {"label":plate.name,"zone":plate.zone,"cosine":-d.dot(plate.n),"start":begin,"end":end}

func surface_hit(piece:String,pos:Vector3,d:Vector3,normal:Vector3)->Dictionary:
    if piece=="GUN_R":piece="GUN"
    if piece=="BELT_R":piece="BELT"
    if piece=="Welded":
        var hull:=envelope(pos,d)
        # Only the frontmost instrument ahead of the actual plate is exterior.
        # Small bevels on its casing do not amplify the part's flat resistance.
        if hull.is_empty() or hull.start>.0001:
            var closest:float=INF if hull.is_empty() else hull.start-.0001
            var picked:=""
            for id in Interior.OPTICS:
                var optic:TriangleMesh=art.traces[id]
                var lens:=optic.intersect_ray((pos-d*.002)*Interior.SCALE,d)
                if lens.is_empty():continue
                var along:=d.dot(lens.position/Interior.SCALE-pos)
                if along<closest:
                    closest=along
                    picked=id
            if picked!="":
                var screen:={"label":cfg.modules[picked].label,"id":picked,"cosine":1.,
                    "zone":"optic_spent" if broken(picked) else "optic"}
                if not hull.is_empty():screen.hull=hull
                return screen
        if not hull.is_empty():return hull
    var s:={"label":"外构件","zone":"base","cosine":absf(normal.dot(d)),"id":""}
    if (piece in ["GUN","BELT","GUN_L","BELT_L"] or store_parts.has(piece)) and cfg.modules.has(piece):
        s.id=piece
        s.zone="gun" if piece.begins_with("GUN") else "feed"
        s.label=cfg.modules[piece].label
    elif piece.ends_with("_Mount") or piece.ends_with("_Bank"):
        s.id=piece.left(1)
        s.zone=leg_zone("hip",s.id)
        s.label=cfg.modules[s.id].label
    elif piece.begins_with("R_") or piece.begins_with("L_"):
        s.zone=leg_zone("leg",piece.left(1))
        s.label="腿部结构"
    elif piece=="Saddle":s.label="机架"
    return s

func leg_zone(zone:String,side:String)->String:
    var specific:=zone+"_"+side
    return specific if cfg.mm.has(specific) else zone

func apply_module(id:String,r:Dictionary,ammo):
    var amount:int=2 if r.left>=ammo.full_damage_mm else 1
    var cost:=resistance(id)
    hurt_module(id,r,amount)
    r.left=maxf(0.,r.left-cost)

# Damage state and the read-only event schema are shared. The AP and HEAT
# paths decide damage amount and spent impact budget independently.
func hurt_module(id:String,r:Dictionary,amount:int):
    var def:Dictionary=cfg.modules[id]
    var old:int=damage.get(id,0)
    var value:=mini(old+amount,int(def.points))
    damage[id]=value
    if store_parts.has(id) and broken(id):
        var slot:Array=store_parts[id]
        stores[slot[0]]=int(stores[slot[0]]) & ~int(slot[1])
        chambers[slot[0]]=stores[slot[0]]!=0
    var state:="失效" if broken(id) else "受损"
    if id=="HUMAN":state="失能" if broken(id) else "受伤"
    if old==value:state="已失能" if id=="HUMAN" else "已失效"
    r.path.append(def.label+state)
    r.events.append({"id":id,"before":old,"after":value,"residual":r.left})

func crossings(start:Vector3,end:Vector3)->Array:
    return Interior.trace(slots,start,end)

func first_module(start:Vector3,end:Vector3)->String:
    for item in crossings(start,end):
        if item.kind=="module":return item.id
    return ""

# Resolve the sight once, then continue the same shot on the original ray.
# The primary armor is always intact even if the external sight is already gone.
func _screen(r:Dictionary,s:Dictionary,ammo,heat:bool)->bool:
    var shell:Dictionary=s.get("hull",{})
    var shell_mm:=0.
    if not shell.is_empty():
        shell_mm=cfg.mm[shell.zone]/maxf(.001,shell.cosine)
        r.shell_zone=shell.label
        r.shell_required=shell_mm
        r.shell_angle=rad_to_deg(acos(clampf(shell.cosine,0.,1.)))
        r.required+=shell_mm
    if r.left<=0.:return false
    var amount:int=HeatJet.severity(r.left,r.pen) if heat else (2 if r.left>=ammo.full_damage_mm else 1)
    hurt_module(s.id,r,amount)
    r.events.back().point=r.entry
    r.contacts.append({"id":s.id,"label":s.label,"kind":"module","feature":"","point":r.entry,
        "distance":0.,"before":r.pen,"after":r.left,"normal":-r.direction,"axis":Vector3.ZERO})
    if shell.is_empty():
        r.result="击穿"
        r.left=0.
        if heat:r.jet.stop="external"
        return false
    var reach:float=shell.start
    var before:float=r.left
    if heat:
        r.jet.strength=before
        r.jet.samples.append({"point":r.entry,"remaining":1.})
        reach=minf(reach,ammo.jet_length)
        r.left=maxf(0.,before*(1.-clampf(ammo.jet_falloff,0.,1.)*reach/maxf(.001,ammo.jet_length)))
        r.required+=before-r.left
    var at:Vector3=r.entry+r.direction*reach
    if heat and ammo.jet_length<=shell.start:
        r.jet.samples.append({"point":at,"remaining":0.})
        r.jet.stop="spent"
        r.segment_end=at
        r.result="射流耗尽"
        r.shell_stop=true
        r.left=0.
        return false
    var bounce:bool=not heat and r.shell_angle>=ammo.bounce_deg
    before=r.left
    r.left=0. if bounce else maxf(0.,before-shell_mm)
    r.shell_stop=r.left<=0.
    r.contacts.append({"id":"SHELL","label":shell.label,"kind":"plate","feature":"","point":at,
        "distance":reach,"before":before,"after":r.left,"normal":-r.direction,"axis":Vector3.ZERO})
    r.path.append(shell.label+("弹开" if bounce else ("截停" if r.shell_stop else "穿透")))
    if heat:r.jet.samples.append({"point":at,"remaining":r.left/r.jet.strength})
    if r.shell_stop:
        r.result="主甲截停"
        r.segment_end=at
        return false
    return true

func shoot(frame:Transform3D,h:Dictionary,dir:Vector3,proof:bool,weapon=Catalog.player_default)->Dictionary:
    if weapon.is_missile():proof=false
    var inv:=frame.affine_inverse()
    var d:Vector3=(inv.basis*dir).normalized()
    var pos:Vector3=inv*h.point
    var s:=surface_hit(str(h.piece),pos,d,(inv.basis*h.normal).normalized())
    var ammo=weapon.cartridge(proof)
    var pen:=penetration(h.distance,proof,weapon)
    var cosine:=clampf(s.cosine,0.,1.)
    var nominal:float=cfg.mm[s.zone]
    var angle:=rad_to_deg(acos(cosine))
    var required:=nominal/maxf(.001,cosine)
    if ammo.high_explosive and not s.has("end"):required=nominal
    var r:={"zone":s.label,"angle":angle,"nominal":nominal,"required":required,
        "ammo":ammo.label,"bounce_deg":ammo.bounce_deg,"source_side":h.get("source_side",""),
        "pen":pen,"left":maxf(0.,pen-required),"path":[],"events":[],"result":"未击穿",
        "entry":pos,"direction":d,"proof":proof,"distance":h.distance,"contacts":[],"fragments":[]}
    var heat:bool=ammo.shaped_charge and not ammo.high_explosive
    if heat:r.jet={"strength":0.,"stop":"shell","samples":[]}
    if pen<=0.:
        r.result="超出射程"
        return _finish_report(r)
    if ammo.high_explosive:
        var normal:Vector3=h.normal
        if normal.dot(dir)>0.:normal=-normal
        if s.get("id","") in Interior.OPTICS:r.optic=s.id
        var breach:bool=s.has("end") and r.left>0.
        if not breach:r.left=0.
        Fragments.burst(self,r,frame,h.point,h.get("blast_parts",[]),ammo,
                h.get("blast_clear",Callable()),normal,str(h.piece),s)
        if breach:Fragments.spall(self,r,pos+d*maxf(0.,s.start),ammo)
        r.blast.breach=breach
        r.result="高爆" if breach or not r.events.is_empty() else "爆风受阻"
        return _finish_report(r)
    if s.get("id","") in Interior.OPTICS:
        r.optic=s.id
        if not _screen(r,s,ammo,heat):return _finish_report(r)
        s=s.hull
    if heat:
        HeatJet.resolve(self,r,s,ammo)
    elif angle>=ammo.bounce_deg:r.result="跳弹"
    elif r.left>0.:
        r.result="击穿"
        if s.has("end"):
            # Keep the established protection zones. A rounded shoulder can
            # lie behind a plate plane. Never trace back before the surface.
            var gate:Vector3=pos+d*s.start
            if build.cabin.surface_entry or r.has("optic"):
                gate=pos+d*maxf(s.start,0.)
            else:r.entry=gate
            r.segment_end=pos+d*s.end
            for contact in crossings(gate,r.segment_end):
                if r.left<=0.:break
                if contact.id==r.get("optic",""):continue
                if r.has("optic"):contact.distance+=s.start
                contact.before=r.left
                if contact.kind=="partition":
                    r.left=maxf(0.,r.left-cfg.mm[contact.id]/maxf(.001,absf(d.dot(contact.axis))))
                    r.path.append(contact.label+("截停" if r.left<=0. else "穿透"))
                elif contact.kind=="module":
                    apply_module(contact.id,r,ammo)
                    r.events.back().point=contact.point
                    r.events.back().feature=contact.feature
                    if contact.feature!="":r.path[-1]+="·"+contact.feature
                # Structural detail has no damage/drag rule. Report contact only.
                contact.after=r.left
                r.contacts.append(contact)
                if r.left<=0.:r.segment_end=contact.point
            if r.contacts.is_empty():r.result="击穿空舱"
            elif r.path.is_empty():r.path.append(r.contacts[0].label+"接触")
        elif s.id!="":
            apply_module(s.id,r,ammo)
            r.events.back().point=pos
        else:r.result="构件贯穿"
    if s.has("end") and r.has("segment_end") and r.result in ["击穿","击穿空舱"]:
        var through:Vector3=pos+d*maxf(0.,s.start) if heat or r.has("optic") else r.entry
        Fragments.spall(self,r,through,ammo)
        if r.result=="击穿空舱" and not r.events.is_empty():r.result="击穿"
    return _finish_report(r)

# An explosion on terrain or another machine uses the very same exterior
# trace as a direct hit. A missed or fully screened target keeps its last hit.
func blast(frame:Transform3D,origin:Vector3,parts:Array,weapon,clear_path:Callable=Callable(),
        distance:float=0.,proof:bool=false)->Dictionary:
    if not weapon:return {}
    var ammo=weapon.cartridge(proof)
    if not ammo.high_explosive:return {}
    var pen:=penetration(distance,proof,weapon)
    if pen<=0.:return {}
    var r:={"zone":"爆风","angle":0.,"nominal":0.,"required":0.,"ammo":ammo.label,
        "bounce_deg":90.,"source_side":"","pen":pen,"left":0.,"path":[],"events":[],
        "result":"高爆","entry":frame.affine_inverse()*origin,"direction":Vector3.RIGHT,
        "proof":proof,"distance":distance,"contacts":[],"fragments":[]}
    Fragments.burst(self,r,frame,origin,parts,ammo,clear_path)
    if r.events.is_empty():return {}
    r.blast.breach=false
    r.entry=r.events[0].point
    r.zone=cfg.modules[r.events[0].id].label
    var dir:Vector3=r.blast.origin.direction_to(r.entry)
    if not dir.is_zero_approx():r.direction=dir
    return _finish_report(r)

func _finish_report(r:Dictionary)->Dictionary:
    if not r.result in ["击穿","构件贯穿","击穿空舱"]:r.left=0.
    last=r
    last_age=0.
    return r
