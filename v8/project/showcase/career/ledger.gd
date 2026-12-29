extends RefCounted
## 战区快照与分队资产一同提交。战场 DP 与机库工业点分开，装上机体的实物不计入库存。
const Supply=preload("res://showcase/career/supply.gd")
const Rules=preload("res://showcase/battle/rules.tres")
const FORMAT:="thing-career/1"
const SLOTS=Supply.SLOTS
const NAMES:=["01 先锋","02 侧卫","03 后卫"]
const PILOTS:=["队长","安德烈","伊万"]
const BONUS:={"胜利":680,"平局":100,"失利":0,"撤退":0}
const PARTICIPATION:=240
const DISABLED_COST:=60
const DAMAGE_COST:=5
const RECOVERY_CREDIT:=40
const MAX_COUNT:=2147483647

var ip:=300
var fleet:Array[Dictionary]=[]
var stock:Dictionary={}
var last_report:Dictionary={}
var sorties:=0
var campaign_state:=""
var service:={"wins":0,"failed":0,"reputation":0,"recent":[]}
var error:=""
var _tokens:Dictionary={}
var _path:=""
var _source:=""
var _locked:=false

func _init():
    _apply(_initial())

func _initial()->Dictionary:
    var units:Array[Dictionary]=[]
    for i in NAMES.size():
        var slots:={"cab":"cab","bed":"frame","L":"foundry","R":"foundry",
            "weapon_l":"","weapon_r":"b8b_r02","armor":"original" if i==1 else "reinforced"}
        units.append({"id":i,"name":NAMES[i],"pilot":PILOTS[i],"slots":slots})
    var parts:={}
    for id in Supply.ids():parts[id]=0
    return {"format":FORMAT,"ip":300,"fleet":units,"stock":parts,"sorties":0,
        "last_report":{},"tokens":{}}

func _snapshot()->Dictionary:
    return {"format":FORMAT,"ip":ip,"fleet":fleet.duplicate(true),"stock":stock.duplicate(),
        "service":service.duplicate(true),"campaign_state":campaign_state,"sorties":sorties,"last_report":last_report.duplicate(true),"tokens":_tokens.duplicate()}

func _apply(state:Dictionary):
    campaign_state=state.get("campaign_state","")
    service=state.get("service",{"wins":0,"failed":0,"reputation":0,"recent":[]})
    ip=state.ip
    fleet.assign(state.fleet)
    stock=state.stock
    sorties=state.sorties
    last_report=state.last_report
    _tokens=state.tokens
    error=""

func _fail(why:String)->bool:
    error=why
    return false

# New careers create their own files. The original company is never used as a template.
func enlist(path:String,world)->bool:
    if not _path.is_empty() or path.is_empty():return _fail("请创建独立档案")
    _path=ProjectSettings.globalize_path(path)
    if FileAccess.file_exists(_path):return _fail("档案已存在，请重新选择")
    if DirAccess.make_dir_recursive_absolute(_path.get_base_dir())!=OK:return _fail("无法创建生涯目录")
    var state:=_initial()
    if world.side==1:
        state.fleet[0].slots.armor="heavy"
        state.fleet[0].name="01 重装"
    if world.role=="merc":state.ip=500
    else:state.stock["reinforced" if world.side==0 else "heavy"]=1
    state.campaign_state=world.encode()
    return _commit(state)

func save_campaign(blob:String,reputation:=-1)->bool:
    if blob.is_empty():return _fail("战区数据为空")
    var next:=_snapshot()
    next.campaign_state=blob
    if reputation>=0:next.service.reputation=reputation
    return _commit(next)

func price(id:String)->int:
    if id not in Supply.ids():return 0
    var part=Supply.find(id)
    return maxi(0,part.cost) if part else 0

func buy(id:String,quantity:int=1)->bool:
    if quantity<=0:return _fail("采购数量必须为正数")
    var unit_price:=price(id)
    if unit_price<=0:return _fail("该部件暂不可采购")
    # 先做整除校验，极大的订单也不会在计算总价时溢出。
    @warning_ignore("integer_division")
    var affordable:=ip/unit_price
    if quantity>affordable:return _fail("工业点不足")
    var held:int=stock.get(id,0)
    if quantity>MAX_COUNT-held:return _fail("采购后库存超出上限")
    var next:=_snapshot()
    next.ip-=unit_price*quantity
    next.stock[id]=held+quantity
    return _commit(next)

func _accepts(slot:String,id:String)->bool:
    return id.is_empty() or (id in Supply.slot_ids(slot) and id in Supply.ids() and Supply.find(id)!=null)

func equip(index:int,slot:String,part_id:String)->bool:
    if index<0 or index>=fleet.size() or slot not in SLOTS:return _fail("无效机体或安装位置")
    if not _accepts(slot,part_id):return _fail("部件与安装位置不匹配")
    var old:String=fleet[index].slots[slot]
    if old==part_id:return _fail("该位置没有变更")
    if part_id!="" and stock.get(part_id,0)<1:return _fail("仓库没有可用备件")
    var next:=_snapshot()
    if old!="":next.stock[old]+=1
    if part_id!="":next.stock[part_id]-=1
    next.fleet[index].slots[slot]=part_id
    return _commit(next)

func _slots_ready(slots:Dictionary)->bool:
    var armed:=false
    for slot in SLOTS:
        var id=slots.get(slot,"")
        if not id is String or not _accepts(slot,id):return false
        if slot in Supply.MOUNTS:
            armed=armed or not id.is_empty()
        elif id.is_empty():return false
    return armed

func ready(index:int)->bool:
    return index>=0 and index<fleet.size() and _slots_ready(fleet[index].slots)

func dp_cost(index:int)->int:
    if index<0 or index>=fleet.size():return 0
    return dp_cost_for_slots(fleet[index].slots)

## 采购试算与战前部署共用规则。缺件返回 0，试算不占用库存。
func dp_cost_for_slots(slots:Dictionary)->int:
    if not _slots_ready(slots):return 0
    var cost:int=Rules.original_dp if slots.armor=="original" else Rules.reinforced_dp
    if slots.armor=="heavy":cost=300
    return cost+Supply.Catalog.weapon_dp(slots.get("weapon_l",""),slots.get("weapon_r",""))

## 胜利后可清扫全场，其他结局只清点已确保的残骸。保留原始标记用于战报。
func settle(summary:Dictionary)->Dictionary:
    var report:=summary.duplicate(true)
    if not _valid_summary(report):
        _fail("战报数据无效")
        return {}
    if _tokens.has(report.token):
        _fail("本场战斗已结算")
        return {}
    var next:=_snapshot()
    var base:=0 if report.result=="撤退" else PARTICIPATION
    var objective:=0 if report.result=="撤退" else floori(minf(60.,report.score[0]+.000001))*2
    var bonus:int=BONUS[report.result]+objective
    var mission:Dictionary=report.get("campaign",{}).get("mission",{})
    if not mission.is_empty():
        if campaign_state.is_empty():
            _fail("任务与战区档案不符")
            return {}
        var success:bool=report.result=="胜利"
        var rep:int=mission.reputation if success else 0
        var contract:int=mission.pay if success else 0
        var performance:=0
        if success:
            var integrity:float=report.get("mission_stats",{}).get("integrity",0.)
            var met:bool=report.elapsed<=60. if mission.kind=="intercept" else integrity>=.6
            if met:performance=120
        objective=performance
        bonus=contract+performance
        report["task_pay"]=contract
        report["standing"]=rep
        next.service.reputation+=rep
        report["standing_total"]=next.service.reputation
        next.service["wins" if success else "failed"]+=1
        next.service.recent.push_front("%s  %s    +%d IP"%[mission.title,report.result,bonus])
        if next.service.recent.size()>12:next.service.recent.pop_back()
    var repair:int=report.losses.player*DISABLED_COST+report.damage*DAMAGE_COST
    var items:={}
    var seen:={}
    var salvage:=0
    for mark in report.marks:
        if report.result!="胜利" and not mark.secured:continue
        if seen.has(mark.uid):continue
        seen[mark.uid]=true
        if mark.owner=="player":
            repair=maxi(0,repair-RECOVERY_CREDIT)
            continue
        salvage+=mark.ip
        if mark.item!="":
            items[mark.item]=items.get(mark.item,0)+1
            next.stock[mark.item]+=1
    var net:=maxi(0,base+bonus+salvage-repair)
    next.ip+=net
    next.sorties+=1
    next.tokens[report.token]=true
    report.merge({"base":base,"bonus":bonus,"objective":objective,"salvage":salvage,"repair":repair,
        "net":net,"balance":next.ip,"items":items},true)
    if report.has("campaign") and not campaign_state.is_empty():
        var world=load("res://showcase/campaign/world.gd").new()
        if not world.restore(campaign_state) or not world.apply_battle(report):
            _fail("战区档案与本次部署不符，战报尚未写入")
            return {}
        world.standings[world.side]=next.service.reputation
        next.campaign_state=world.encode()
    report["stock_at_signing"]=next.stock.duplicate()
    next.last_report=report
    return report.duplicate(true) if _commit(next) else {}

# JSON 数字读回为浮点数，验证非负整数后恢复计数类型。
func _number(value:Variant)->bool:
    return (value is int or value is float) and is_finite(value) and value>=0

func _counts(row:Dictionary,fields:Array)->bool:
    for key in fields:
        var n=row.get(key)
        if not _number(n) or n>MAX_COUNT or int(n)!=n:return false
        row[key]=int(n)
    return true

func _valid_summary(r:Dictionary)->bool:
    if not r.get("token") is String or r.token.strip_edges().is_empty():return false
    if not r.get("reason") is String or not BONUS.has(r.get("result")):return false
    if not _number(r.get("elapsed")) or not _counts(r,["damage"]):return false
    if not r.get("score") is Array or r.score.size()!=2:return false
    if not _number(r.score[0]) or not _number(r.score[1]):return false
    if not r.get("losses") is Dictionary or not _counts(r.losses,["player","ally","enemy"]):return false
    if not r.get("marks") is Array:return false
    for mark in r.marks:
        if not mark is Dictionary or not _counts(mark,["uid","ip"]):return false
        if mark.get("owner") not in ["player","ally","enemy"] or not mark.get("secured") is bool:return false
        if not mark.get("item") is String or (mark.item!="" and mark.item not in Supply.ids()):return false
    return true

func _valid_stock(parts:Variant)->bool:
    if not parts is Dictionary or not _counts(parts,parts.keys()):return false
    for id in parts:
        if id not in Supply.ids() or Supply.find(id)==null:return false
    return true

func _valid(state:Variant)->bool:
    if not state is Dictionary or not state.get("format") is String or state.format!=FORMAT:return false
    if not _counts(state,["ip","sorties"]) or not _valid_stock(state.get("stock")):return false
    if not state.get("campaign_state","") is String:return false
    if state.has("service"):
        if not state.service is Dictionary or not _counts(state.service,["wins","failed","reputation"]):return false
        if not state.service.get("recent") is Array or state.service.recent.size()>12:return false
        for line in state.service.recent:
            if not line is String:return false
    # 版本内新增的商品可直接进目录，旧档默认未持有。
    for id in Supply.ids():
        if not state.stock.has(id):state.stock[id]=0
    if not state.get("fleet") is Array or state.fleet.size()!=NAMES.size():return false
    for i in NAMES.size():
        var row=state.fleet[i]
        if not row is Dictionary or not _counts(row,["id"]) or row.id!=i:return false
        if not row.get("name") is String or not row.get("pilot") is String:return false
        if not row.get("slots") is Dictionary:return false
        # 旧版仅有右炮。缺省左挂位只在内存里补空，不生成库存，不重写原档。
        if not row.slots.has("weapon_l") and row.slots.size()==SLOTS.size()-1:
            row.slots.weapon_l=""
        if row.slots.size()!=SLOTS.size():return false
        for slot in SLOTS:
            if not row.slots.get(slot) is String or not _accepts(slot,row.slots[slot]):return false
    if not state.get("tokens") is Dictionary or state.tokens.size()!=state.sorties:return false
    for token in state.tokens:
        if not token is String or token.is_empty() or not state.tokens[token] is bool or not state.tokens[token]:return false
    var r=state.get("last_report")
    if not r is Dictionary:return false
    if state.sorties==0:return r.is_empty()
    if not _valid_summary(r) or not state.tokens.has(r.token):return false
    return _counts(r,["base","bonus","objective","salvage","repair","net","balance"]) and _valid_stock(r.get("items"))

func load_profile(path:String)->bool:
    _locked=true
    if path.strip_edges().is_empty():return _fail("未指定机库档案路径")
    _path=ProjectSettings.globalize_path(path)
    if DirAccess.dir_exists_absolute(_path):return _fail("机库档案路径指向文件夹")
    if not FileAccess.file_exists(_path):
        if DirAccess.make_dir_recursive_absolute(_path.get_base_dir())!=OK:return _fail("无法创建档案目录")
        _source=""
        _locked=false
        _locked=not _commit(_initial())
        return not _locked
    var file:=FileAccess.open(_path,FileAccess.READ)
    if not file:return _fail("无法读取机库档案")
    _source=file.get_as_text()
    file.close()
    var parser:=JSON.new()
    if parser.parse(_source)!=OK or not _valid(parser.data):
        return _fail("机库档案损坏或版本不兼容，已停止写入")
    _apply(parser.data)
    _locked=false
    return true

## 先核对磁盘版本、写入同目录临时文件，发布成功后才替换内存状态。
func _commit(next:Dictionary)->bool:
    if _locked:return _fail("档案写入已锁定，请重新载入")
    if not _valid(next):return _fail("机库数据未通过校验")
    if not _path.is_empty():
        var exists:=FileAccess.file_exists(_path)
        if exists!=(_source!="") or (exists and FileAccess.get_file_as_string(_path)!=_source):
            return _fail("机库档案已改变，请重新载入")
        var text:=JSON.stringify(next,"  ",true,true)
        var tmp:="%s.%s.%s.tmp"%[_path,OS.get_process_id(),Time.get_ticks_usec()]
        var file:=FileAccess.open(tmp,FileAccess.WRITE)
        if not file:return _fail("无法写入机库档案 · "+error_string(FileAccess.get_open_error()))
        var wrote:=file.store_string(text)
        file.close()
        if not wrote or FileAccess.get_file_as_string(tmp)!=text or DirAccess.rename_absolute(tmp,_path)!=OK:
            DirAccess.remove_absolute(tmp)
            return _fail("机库档案保存失败")
        _source=text
    _apply(next)
    return true
