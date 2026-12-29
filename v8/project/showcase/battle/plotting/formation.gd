extends RefCounted
## A draft holds orders only. The V8 operation owns roster, resources and time.
const BAND:=Rect2(30.,132.,100.,17.)
var band:=BAND
const PILOT:=0
const AUTO:=1
const HOLD:=2
const ROLES:=["亲驾","AI","预备"]
var role:=[PILOT,AUTO,HOLD]
var positions:=[Vector3(74,0,139),Vector3(86,0,139),Vector3(53,0,140)]
var headings:=[-PI*.5,-PI*.5,-PI*.5]

func assign(id:int,job:int):
    if job==PILOT:
        for i in role.size():
            if role[i]==PILOT:role[i]=AUTO
    role[id]=job

func pilot()->int:
    return role.find(PILOT)

func cost(operation)->int:
    var total:=0
    for id in role.size():
        if role[id]!=HOLD:total+=operation.roster[id].cost
    return total

func check_spot(b,id:int,p:Vector3)->String:
    if not p.is_finite() or not is_zero_approx(p.y) or not band.has_point(Vector2(p.x,p.z)):return "请放在绿色布阵区内"
    for obstacle in b.solids:
        if p.x>obstacle.position.x-1.6 and p.x<obstacle.end.x+1.6 and p.z>obstacle.position.z-1.6 and p.z<obstacle.end.z+1.6:
            return "此处有障碍，请移开机体"
    if b.op.mission and b.op.mission.truck_team>=0 and p.distance_to(Vector3(80,0,139))<5.:
        return "请避开运输车通道"
    for unit in b.field.walkers:
        if b._position(unit).distance_to(p)<4.2:return "位置已被占用"
    if not b.started:
        for other in role.size():
            if id!=other and role[other]!=HOLD and positions[other].distance_to(p)<6.:
                return "与 %02d 号机距离不足 6 m"%(other+1)
    return ""

func check(b)->String:
    if b.started or b.op.result!="":return "已下达命令"
    if role.count(PILOT)!=1:return "请指定一台亲驾机体"
    var over:=cost(b.op)-int(b.op.dp.player)
    if over>0:return "超支 %d DP，请留预备队"%over
    for id in role.size():
        if role[id]==HOLD:continue
        if not b.op.can_deploy(id):return "%02d 号机无法出击"%(id+1)
        if not is_finite(headings[id]):return "朝向无效"
        var warning:=check_spot(b,id,positions[id])
        if not warning.is_empty():return "%02d  %s"%[id+1,warning]
    return ""
