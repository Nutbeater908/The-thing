extends RefCounted
## One incident seen from both sides. The first two sorties take real, expiring
## orders. The last two are available whenever the company chooses to intervene.
const TITLES:=["报到","前线","特别运输","封存区","异常残骸","未知信号","第一章完结"]
const SIDES:=["南方","北方"]
const FRONT:=["support","defense"]
const TRANSIT:=["escort","intercept"]
const MILL:=4     # Sector.PLACES: 轧钢厂, 东港 and 东铁桥.
const PORT:=5
const BRIDGE:=8
const ACTIONS:=["确认报到","出发接应","追踪车队","前往封存区","前往回收","签收电报","已归档"]

var stage:=0
var history:Array[String]=[]
var evidence:=""
var job_id:=-1
# The paper trail can outlive a failed sortie or a change of employer.
var _outcome:=""
var _issuer:=-1

func active()->bool:
    return job_id!=-1

func snapshot()->Dictionary:
    return {"stage":stage,"history":history.duplicate(),"job":job_id,
        "issuer":_issuer,"outcome":_outcome,"evidence":evidence}

func restore(data:Dictionary)->bool:
    var next=data.get("stage")
    var job=data.get("job")
    if not next is int or next<0 or next>=TITLES.size() or not job is int:return false
    if data.get("outcome") not in ["","胜利","失利","撤退","移交"]:return false
    if data.get("evidence","") not in ["","现场录音","封存构件"]:return false
    if not data.get("history") is Array or data.history.size()>next:return false
    for line in data.history:
        if not line is String:return false
    if job==-1:
        if data.get("issuer")!=-1:return false
    else:
        if data.get("issuer") not in [0,1] or next not in [1,2,3,4]:return false
        if (next<=2 and job<=0) or (next>2 and job!=-100-next):return false
    stage=next
    history.assign(data.history)
    job_id=job
    _issuer=data.issuer
    _outcome=data.outcome
    evidence=data.get("evidence","")
    return true

func _release():
    job_id=-1
    _issuer=-1

func cancel(w):
    if not active():return
    if job_id>0 and w.dispatch.active_id==job_id:w.dispatch.cancel()
    _release()
    if w.pursuing:
        w.pursuing=false
        w.route.clear()

func jump(w,index:int):
    cancel(w)
    stage=clampi(index,0,TITLES.size()-1)
    _outcome=""
    history.clear()
    evidence=""

func _advance(w,note:String,result:="")->String:
    history.append("%02d:%02d  %s  %s"%[floori(w.sim.minute/60.),w.sim.minute%60,SIDES[w.side],note])
    _release()
    _outcome=result
    stage+=1
    var line:String="第一章  /  "+TITLES[stage]
    w.sim.log_event(line)
    return line

func _special(w)->Dictionary:
    var id:=MILL if stage==3 else (BRIDGE if _outcome in ["撤退","失利"] else PORT)
    var site:Dictionary=w.sim.sites[id]
    var kind:="recover"
    var goal:="控制 A 区收容构件，掩护回收队接应"
    if stage==3:
        if site.owner==w.side:
            kind="defense"
            goal="守住 A 区，保护封存车间"
        else:
            kind="assault"
            goal="夺取封存车间，在 A 区累计控制 12 秒"
    return {"id":-100-stage,"story":stage,"kind":kind,"team":w.side,"site":id,
        "title":TITLES[stage]+" · "+site.name,"desc":goal,"pay":680 if stage==3 else 760,
        "reputation":3,"priority":"A","convoy":-1,"pos":site.pos}

func target(w)->Dictionary:
    if not active() or w.side!=_issuer:return {}
    if stage>=3:return _special(w)
    if w.dispatch.active_id!=job_id:return {}
    var job:Dictionary=w.dispatch.find(job_id)
    if job.is_empty() or job.team!=w.side:return {}
    var copy:=job.duplicate()
    copy.story=stage
    return copy

# Only choose here. Reading a cable or redrawing the map must never spawn a truck.
func _preference(w)->Array:
    if stage==1:return ["defense","support"] if w.side==0 else FRONT
    return TRANSIT if w.sim.sites[MILL].owner==w.side else ["intercept","escort"]

func _candidate(w)->Dictionary:
    if stage>2:return _special(w)
    var kinds:=_preference(w)
    var best:Dictionary={}
    var cost:=INF
    for job in w.dispatch.jobs:
        if job.team!=w.side or job.kind not in kinds or job.expires<=w.sim.minute:continue
        var site:Dictionary=w.sim.sites[job.site]
        if job.kind=="support":
            if w.sim.units[job.unit].hp<=0:continue
        elif site.owner!=(1-w.side if job.kind=="intercept" else w.side):continue
        var distance:float=w.player.distance_to(job.pos)
        # Prefer a track we can actually reach. Relief calls can disappear as soon
        # as the vanguard drives off the attackers.
        var score:=distance+(0. if job.kind==kinds[0] else 6.)
        if job.expires-w.sim.minute<distance*2.5:score+=12.
        if score<cost:
            cost=score
            best=job
    return best

func begin(w)->String:
    if stage==0:return _advance(w,"签订勤务合同" if w.role=="merc" else "分队报到")
    if stage==5:return _advance(w,"收到未知信号，电文已归档")
    if stage==6:return "第一章已完结，战区仍在运转"
    if active():return "已接令  /  "+TITLES[stage]
    if w.dispatch.active_id>=0:return "请先完成或放弃当前委托"
    if stage<=2:
        var order:Dictionary=_candidate(w)
        if order.is_empty():
            for kind in _preference(w):
                var created:int=w.dispatch.force(kind,MILL,w.side)
                if created>0:
                    order=w.dispatch.find(created)
                    break
        if order.is_empty():
            return _transfer(w)
        if not w.dispatch.accept(order.id):return "战况已变，请重新查收电报"
        job_id=order.id
    else:job_id=-100-stage
    _issuer=w.side
    return "已接令  /  "+target(w).title

func _transfer(w)->String:
    var note:="前线行动结束，收到调车令" if stage==1 else "运输行动结束，查到运单存根"
    return _advance(w,note,"移交")

func sync(w)->String:
    if not active():return ""
    if w.side!=_issuer:
        cancel(w)
        return "指挥关系已变，请重新查收电报"
    if job_id>0:
        if w.dispatch.find(job_id).is_empty():return _transfer(w)
        if w.dispatch.active_id!=job_id:
            _release()
            return "已交还委托，可重新接取主线"
    elif w.dispatch.active_id>=0:
        _release()
        return "特别行动暂停，优先执行当前委托"
    return ""

func settle(w,report:Dictionary):
    if not active():return
    var task:Dictionary=report.get("campaign",{}).get("mission",{})
    if task.get("story")!=stage or task.get("id")!=job_id or w.side!=_issuer:return
    var result:String=report.result
    if result not in ["胜利","撤退"]:result="失利"
    var note:String=TITLES[stage]+" · "+result
    if stage==4:
        evidence="封存构件" if result=="胜利" else "现场录音"
        note+="，构件入库" if result=="胜利" else "，带回录音"
    _advance(w,note,result)

func brief(w)->Dictionary:
    var side:String=SIDES[w.side]
    var merc:bool=w.role=="merc"
    var sender:=side+("联络处" if merc else "战区司令部")
    var action:String=ACTIONS[stage]
    var body:=""
    var goal:=""
    var pos:Vector2=w.player
    var job:Dictionary=target(w)
    if stage in [1,2,3,4]:
        if job.is_empty():job=_candidate(w)
        pos=job.get("pos",w.sim.sites[MILL].pos)
        if active():action="跟随目标"
    var success:=_outcome=="胜利"
    match stage:
        0:
            body="北河三座桥都在交火。守住工厂和它的补给线，南岸的机群就能撑下去。" if w.side==0 else "北厂已经开工。先头部队正在争夺三座桥，司令部要求尽快接管南岸的轧钢厂。"
            body+="合同按次结算，机库归你自己管。首批委托已经发到车上。" if merc else "接管分队，在机库清点装备。收到第一封前线电报后，你自行决定出击时机。"
            goal="向%s报到"%sender
        1:
            body="守桥部队扣下一辆空车。司机拿着军方通行证，只肯说自己要去装货。先稳住渡口，再来查这件事。" if w.side==0 else "先头部队报告，南岸有一批空车逆着撤退的人流往前线开。先接应渡河的友军，留意车上的白色封条。"
            goal=job.get("title","联络前线部队")
            if not active() and job.get("kind")=="defense":action="出发增援"
        2:
            body="前线送来一张调车令。" if success else "前线电台转来半截调车令。"
            var escort:bool=job.get("kind",_preference(w)[0])=="escort"
            if escort:body+="车队多装了一只白封条的铁箱，箱号四十七。司机奉命让它优先于伤员过桥。跟紧运输车，别让箱子落到对面。"
            else:body+="敌方车队获准优先过桥，连伤员都要给它让路。截停运输车，查清那只贴白封条的四十七号箱从哪里来。"
            goal=job.get("title","追查四十七号箱")
        3:
            body="四十七号箱的运单上盖着轧钢厂的印章。" if success else "调度员找到了四十七号箱的运单存根。发货人是轧钢厂。"
            body+="那间车间已经停产十年。守住厂门，让档案员进去查账。" if job.kind=="defense" else "那间车间已经停产十年。随友军夺取厂门，别炸坏里面的账册。"
            goal=job.desc
        4:
            sender=side+"战场回收队"
            if success:body="账册显示，同批货物有一件在东港装卸时摔出了箱子。工人说它像机腿关节，内圈在自己转。保护现场，等我们接应。"
            elif _outcome in ["撤退","失利"]:body="没拿到账册。东铁桥的巡道员在一节翻倒的货车旁发现了白封条，旁边有个还在转的金属环。去把它带回来。"
            else:body="东港的工人在货场找到一只摔坏的铁箱，白封条底下露出一个还在转的金属环。等回收队赶到再打开。"
            goal=w.sim.sites[job.site].name+" · "+job.desc
        5:
            sender=side+"通信值班室"
            body="拆箱时，金属环在没接电的情况下转了三圈。电台同时收到了三声短音。" if success else "我们把现场录音倒回去听了几遍。金属环每转一圈，电台里就多一声短音。"
            body+="刚才两岸又收到了同一段信号。测向站把方位标在图上，三条线交汇的地方没有发射台。"
            goal="签收值班记录"
        6:
            sender="机库档案室"
            body="四十七号箱的档案已封存。双方继续争夺北河渡口。你可以继续接取委托、整备机体或随友军出战。"
            goal="自由行动"
    return {"title":TITLES[stage],"sender":sender,"body":body,"goal":goal,"action":action,"pos":pos}
