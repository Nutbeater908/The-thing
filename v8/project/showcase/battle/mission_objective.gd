extends RefCounted
## One live objective per accepted contract. No roster copies, rewards or strategic
## state here. Current action, brief and report read the same counters.
const TITLES:={"support":"紧急支援","defense":"据点防御","escort":"运输护送","intercept":"机动截击",
    "assault":"封存区夺取","recover":"异常残骸"}
const LIMIT:={"support":120.,"defense":75.,"escort":100.,"intercept":100.,"assault":120.,"recover":120.}
const AID_SECONDS:=8.
const BREACH_SECONDS:=18.
const HOLD_SECONDS:=12.
const SEAL_SECONDS:=4.
const CASE_AT:=Vector3(80.,.73,72.)
const EPS:=.000001

var kind:String
var title:String
var truck_team:=-1
var initial_hp:=100
var protected:Array[int]=[]
var vanguard:Array[int]=[]
var survivors:=0
var secure:=0.
var breach:=0.
var inside:=false
var contested:=false
var condition:=1.
var progress:=0.
var course:=PackedVector3Array()
var sealed:=false

func _init(spec:Dictionary,roster:Array):
    kind=spec.kind
    title=TITLES[kind]
    if kind in ["escort","intercept"]:
        truck_team=0 if kind=="escort" else 1
        initial_hp=clampi(int(spec.get("hp",100)),1,100)
        condition=initial_hp/100.
        course=load("res://showcase/battle/convoy.gd").course(truck_team)
    elif kind in ["support","defense","assault"]:
        for row in roster:
            if row.eta>0.:continue
            if row.owner=="ally" and kind!="assault" and protected.size()<2:protected.append(row.id)
            if row.owner=="enemy" and kind in ["support","assault"] and vanguard.size()<2:vanguard.append(row.id)
        survivors=protected.size()

func drop(id:int,p:Vector3)->Vector3:
    if id in protected:return Vector3(68. if protected.find(id)==0 else 92.,0,85.)
    if id in vanguard:return Vector3(68. if vanguard.find(id)==0 else 92.,0,74. if kind=="assault" else 58.)
    return p

func prepare(id:int,t):
    if kind!="support":return
    if id in protected:
        if id==protected[0]:
            # First survivor arrived with damaged cooling and reduced travel speed.
            t.node.armor.damage.RAD=t.node.armor.cfg.modules.RAD.points
        t.gun.observe_at=0.
    elif id in vanguard:t.gun.observe_at=0.

func _finish(op,success:bool,why:String):
    op.result="胜利" if success else "失利"
    op.reason=why

func advance(op,dt:float,blue:int,red:int,squad:int,truck):
    var friendly:=false
    var hostile:=false
    for r in op.roster:
        if r.status not in ["active","reserve"] or r.eta>op.duration:continue
        if r.team==0:friendly=true
        else:hostile=true
    var timeout:bool=op.elapsed+EPS>=op.duration
    if truck_team>=0:
        # Even a completely defeated escort can leave a moving truck behind.
        if truck:
            condition=0. if truck.destroyed else float(truck.hp)/maxi(1,truck.max_hp)
            progress=clampf(truck.progress,0.,1.)
            if truck.destroyed:
                _finish(op,kind=="intercept","截停敌方运输车" if kind=="intercept" else "护送的运输车被击毁")
                return
            if truck.arrived:
                _finish(op,kind=="escort","运输车已抵达接收点" if kind=="escort" else "敌方运输车已驶离")
                return
        if not friendly:_finish(op,false,"我方兵力耗尽，行动中止")
        elif timeout:_finish(op,false,"超时，运输车未抵达" if kind=="escort" else "超时，未截停运输车")
        return
    inside=squad>0
    contested=blue>0 and red>0
    if kind in ["assault","recover"]:
        _advance_site(op,dt,red,timeout)
    elif kind=="support":
        survivors=0
        for id in protected:
            if op.roster[id].status in ["active","reserve"]:survivors+=1
        condition=float(survivors)/protected.size() if not protected.is_empty() else 1.
        if inside and red==0:secure=minf(AID_SECONDS,secure+dt)
        progress=secure/AID_SECONDS
        op.holder=0 if inside and red==0 else -1
        if not friendly:_finish(op,false,"支援部队已失去作战能力")
        elif survivors==0 and not protected.is_empty():_finish(op,false,"待援友军全部失能")
        elif not hostile:_finish(op,true,"来袭部队已被击退")
        elif secure+EPS>=AID_SECONDS:_finish(op,true,"分队接应成功，包围已解除")
        elif timeout:_finish(op,false,"超时，未能完成接应")
    else:
        if red>0 and blue==0:breach=minf(BREACH_SECONDS,breach+dt)
        else:breach=0.
        condition=1.-breach/BREACH_SECONDS
        progress=op.elapsed/op.duration
        op.holder=-1 if breach>0. else 0
        if not friendly:_finish(op,false,"守备部队已被消灭")
        elif breach+EPS>=BREACH_SECONDS:_finish(op,false,"敌方攻占防区")
        elif not hostile:_finish(op,true,"来袭部队已被击退")
        elif timeout:_finish(op,true,"援军抵达，防区守住")

# Only the deployed company can claim the site. Allies may hold off defenders.
# A second pilot can take over recovery if the first one is disabled.
func _advance_site(op,dt:float,red:int,timeout:bool):
    var squad_available:=false
    for row in op.roster:
        if row.owner=="player" and row.status in ["active","reserve"]:
            squad_available=true
            break
    var recovery:=kind=="recover"
    var required:=HOLD_SECONDS+(SEAL_SECONDS if recovery else 0.)
    condition=1.-op.elapsed/op.duration
    if inside and (red==0 or sealed):
        secure=minf(required,secure+dt)
    sealed=recovery and secure+EPS>=SEAL_SECONDS
    progress=secure/required
    op.holder=0 if inside and red==0 else (1 if red>0 and not contested else -1)
    if not squad_available:_finish(op,false,"分队全部失能，行动中止")
    elif secure+EPS>=required:
        _finish(op,true,"回收队抵达，封存构件已交接" if recovery else "守军撤离，封存区已接管")
    elif timeout:_finish(op,false,"超时，未能交接构件" if recovery else "超时，未能接管封存区")

func objective()->String:
    match kind:
        "support":return "分队进入 A 区并接应友军" if not protected.is_empty() else "分队进入 A 区解除威胁"
        "assault":return "排除 A 区守军，接管封存区"
        "recover":return "留守 A 区，等待回收队" if sealed else "清空 A 区，收容封存构件"
        "defense":return "坚守 A 区至援军抵达"
        "escort":return "保护运输车抵达北端"
        _:return "运输车驶出南端前将其击毁"

func instructions()->Array:
    match kind:
        "support":
            return ["本队进入 A 区，清空区内敌机累计 8 秒。",
                "至少保住一台受困友军。" if not protected.is_empty() else "友军已失联，分队独立执行。",
                "击退全部来敌也可完成支援。"]
        "assault":return ["本队进入 A 区，击退区内守军。","无敌机时累计驻守 12 秒。","消灭守军后仍须本队进场接管。"]
        "recover":return ["本队进入 A 区，排敌收容 4 秒。","收容后留守 12 秒，等回收队接应。","接应期间允许交火，离区暂停。"]
        "defense":return ["守住 A 区 75 秒或击退全部来敌。","敌方连续独占 18 秒，防线失守。","我方进入 A 区即可打断敌方占领。"]
        "escort":return ["护送蓝色运输车沿西侧通道向北。","抵达北端接收点即完成护送。","运输车被毁或未按时送达则失败。"]
        _:return ["北端敌方运输车正沿西侧通道南下。","在它驶离南端前击毁运输车。","可绕开护卫，优先攻击运输车。"]

func detail()->String:
    match kind:
        "support":
            var allies:="友军 %d / %d"%[survivors,protected.size()] if not protected.is_empty() else "独立行动"
            return "%s    /    接应 %.1f / 8 秒"%[allies,secure]
        "assault":return "接管  %.1f / 12 秒"%secure
        "recover":
            if sealed:return "等待接应    /    还需 %.1f 秒"%maxf(0.,SEAL_SECONDS+HOLD_SECONDS-secure)
            return "收容  %.1f / 4 秒"%secure
        "defense":return "敌方独占  %.1f / 18 秒"%breach
        _:return "运输车耐久  %d%%    /    路程  %d%%"%[roundi(condition*100.),floori(progress*100.)]

func status()->String:
    match kind:
        "support":
            if contested:return "清空敌军"
            return "正在接应" if inside else "进入 A 区"
        "assault","recover":
            if not inside:return "进入 A 区"
            if sealed:return "守候接应"
            if contested:return "清空敌军"
            return "收容中" if kind=="recover" else "接管中"
        "defense":
            if breach>0:return "回防 A 区"
            return "交战中" if contested else "坚守中"
        _:return "向北护送" if truck_team==0 else "拦截南下"

func stats()->Dictionary:
    return {"kind":kind,"objective":objective(),"integrity":clampf(condition,0.,1.),
        "progress":clampf(progress,0.,1.),"survivors":survivors}
