extends RefCounted
## 战斗只在这里推进编制、部署点与据点。机体的运动和毁伤由场景负责。
const Objective=preload("mission_objective.gd")
const Rules=preload("rules.gd")
const DEFAULT=preload("rules.tres")
const EPS:=0.000001

var rules:Rules
var mission:Objective
var roster:Array=[]
var dp:Dictionary={"player":0,"ally":0,"enemy":0}
var elapsed:=0.
var duration:float
var score:Array=[0.,0.]
var goal:float
var progress:=0.
var holder:=-1
var contested:=false
var majority:=-1
var result:=""
var reason:=""
var objective_name:="轧制大厅"
var _supply_at:float
var _ai_order:Array[int]=[]
var _cursor:=0

func _init(front_pack:=true, config:Rules=DEFAULT):
    rules=config
    duration=rules.duration
    goal=rules.score_goal
    _supply_at=rules.supply_period
    dp.player=rules.player_dp
    _register("player","01 先锋","队长",front_pack,0,0.)
    _register("player","02 侧卫","安德烈",false,1,0.)
    _register("player","03 后卫","伊万",true,0,0.)
    # 两军交错排队。同一侧的出生点被挡住时，下一次轮询仍能派出其他机体。
    for i in maxi(rules.ally_arrivals.size(),rules.enemy_arrivals.size()):
        if i<rules.ally_arrivals.size():
            _register("ally","友军 %02d"%(i+1),"友军驾驶员",i%2==0,i%2,rules.ally_arrivals[i])
        if i<rules.enemy_arrivals.size():
            _register("enemy","敌军 %02d"%(i+1),"敌军驾驶员",i%2==0,i%2,rules.enemy_arrivals[i])

func assign_mission(spec:Dictionary):
    if spec.get("kind","") not in Objective.TITLES:return
    mission=Objective.new(spec,roster)
    duration=Objective.LIMIT[mission.kind]
    if mission.kind=="defense":holder=0

func _register(owner:String,title:String,pilot:String,pack:bool,lane:int,eta:float):
    var cost:=rules.reinforced_dp if pack else rules.original_dp
    var id:=roster.size()
    roster.append({"id":id,"owner":owner,"team":1 if owner=="enemy" else 0,
        "name":title,"pilot":pilot,"cost":cost,"reinforced":pack,
        "status":"reserve","lane":lane,"eta":maxf(0.,eta)})
    if owner!="player":
        _ai_order.append(id)
        if eta<=0.:dp[owner]+=cost

func can_deploy(id:int)->bool:
    if not result.is_empty() or id<0 or id>=roster.size():return false
    var unit:Dictionary=roster[id]
    if unit.status!="reserve" or unit.eta>0. or unit.cost>dp[unit.owner]:return false
    if unit.owner=="player":return true
    var limit:=rules.ally_limit if unit.team==0 else rules.enemy_limit
    for other in roster:
        if other.owner==unit.owner and other.status=="active":
            limit-=1
            if limit<=0:return false
    return true

func deploy(id:int,lane:int)->bool:
    if lane not in [0,1] or not can_deploy(id):return false
    var unit:Dictionary=roster[id]
    dp[unit.owner]-=unit.cost
    unit.status="active"
    unit.lane=lane
    return true

func next_ai()->int:
    for i in _ai_order.size():
        var id:=_ai_order[_cursor]
        _cursor=(_cursor+1)%_ai_order.size()
        if can_deploy(id):return id
    return -1

func disable(id:int)->bool:
    if not result.is_empty() or id<0 or id>=roster.size():return false
    if roster[id].status!="active":return false
    roster[id].status="disabled"
    return true

## 下次后援的剩余秒数。已到达但等待部署的部队另看 roster。
func next_support(owner:String)->float:
    if not result.is_empty():return -1.
    if owner=="player":
        if _supply_at>duration:return -1.
        for unit in roster:
            if unit.owner=="player" and unit.status=="reserve":return maxf(0.,_supply_at-elapsed)
        return -1.
    var next:=INF
    for unit in roster:
        if unit.owner==owner and unit.status=="reserve" and unit.eta>0.:
            next=minf(next,unit.eta)
    return maxf(0.,next-elapsed) if next<=duration else -1.

func _advance_reserves():
    if elapsed+EPS>=_supply_at:
        var pulses:=1+floori((elapsed+EPS-_supply_at)/rules.supply_period)
        dp.player+=pulses*rules.supply_dp
        _supply_at+=pulses*rules.supply_period
    for unit in roster:
        if unit.eta>0. and unit.eta<=elapsed+EPS:
            dp[unit.owner]+=unit.cost
            unit.eta=0.

# 所有机体同一帧的失能事件先全部提交，避免同时被击毁时按遍历顺序定胜负。
func _check_forces():
    var blue:=false
    var red:=false
    for unit in roster:
        if unit.status not in ["active","reserve"] or unit.eta>duration:continue
        if unit.team==0:blue=true
        else:red=true
        if blue and red:return
    if blue or red:
        result="胜利" if blue else "失利"
        reason="敌方兵力耗尽" if blue else "我方兵力耗尽"
    else:
        result="平局"
        reason="双方均已失去作战能力"

func _advance_capture(seconds:float,side:int):
    var end:=1. if side==0 else -1.
    var time_to_hold:=absf(end-progress)*rules.capture_time
    progress=move_toward(progress,end,seconds/rules.capture_time)
    if progress*end>=-EPS and holder!=side:holder=-1
    if seconds+EPS<time_to_hold:return
    holder=side
    progress=end
    # 仅计入完全占领后的时间，跨越占领边界的大帧与小帧一致。
    score[side]+=maxf(0.,seconds-time_to_hold)
    if score[side]+EPS>=goal:
        score[side]=goal
        result="胜利" if side==0 else "失利"
        reason=("我方控制" if side==0 else "敌方控制")+objective_name

func points(team:int)->int:
    return floori(score[team]+EPS)

func tick(dt:float,blue:int,red:int,squad:=0,truck=null):
    if not result.is_empty() or dt<0. or not is_finite(dt):return
    contested=blue>0 and red>0
    majority=-1
    if mission:
        var advance:=minf(dt,duration-elapsed)
        elapsed+=advance
        _advance_reserves()
        mission.advance(self,advance,blue,red,squad,truck)
        return
    _check_forces()
    if not result.is_empty():return
    var seconds:=minf(dt,duration-elapsed)
    if blue!=red and (not contested or rules.majority_capture):
        var side:=0 if blue>red else 1
        var end:=1. if side==0 else -1.
        var pace:=.5 if contested else 1.
        if contested:majority=side
        var needed:float=absf(end-progress)*rules.capture_time+goal-score[side]
        seconds=minf(seconds,needed/pace)
        _advance_capture(seconds*pace,side)
    elapsed+=seconds
    _advance_reserves()
    if elapsed+EPS>=duration and result.is_empty():
        elapsed=duration
        var lead:float=points(0)-points(1) if rules.majority_capture else score[0]-score[1]
        result="平局" if absf(lead)<=EPS else ("胜利" if lead>0. else "失利")
        reason="时间耗尽 · 双方同分" if result=="平局" else "时间耗尽 · 按控制积分结算"

func withdraw():
    if not result.is_empty():return
    for unit in roster:
        if unit.owner=="player" and unit.status=="active":unit.status="withdrawn"
    result="撤退"
    reason="分队已撤离交战区"
