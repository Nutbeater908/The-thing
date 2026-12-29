extends RefCounted
## Strategic orders. Trial controls alter only the copied map until the player keeps it.
const LABELS={"jobs":"作战委托  J","back":"返回","south":"南方","north":"北方","journal":"记录",
    "job0":"","job1":"","job2":"","job3":"","prev":"上一页","next":"下一页",
    "accept":"接取并前往","center":"定位","cancel":"放弃","orders":"任务测试  J",
    "gen_support":"生成支援","gen_defense":"生成防御","gen_escort":"生成护送","gen_intercept":"生成截击",
    "crisis":"补给危机","new_truck":"追加车队","jump":"跳转并接单","pass_job":"裁定成功","fail_job":"裁定失败"}
const EXTRA={"support":"待援友军存活至少 60%","defense":"防线完整度至少 60%","escort":"车辆耐久至少 60%","intercept":"60 秒内截停"}
var host
var d
var opened:=false
var tab:=0
var selection:=-1
var rows:Array[int]=[]
var page:=0
var confirm:=-1
var last_trial:=-1

func setup(owner_node):
    host=owner_node
    d=host.world.dispatch

func choose(id:int):
    var job:Dictionary=d.find(id)
    if job.is_empty():return
    selection=id
    tab=job.team
    confirm=-1
    _refresh()
    page=maxi(0,floori(rows.find(id)/4.))

func _refresh():
    rows.clear()
    if tab==2:return
    if d.active_id>=0 and tab==d.player_side:rows.append(d.active_id)
    for j in d.jobs:
        if j.team==tab and j.id!=d.active_id:rows.append(j.id)
    if selection not in rows:
        selection=rows[0] if rows else -1
        page=0
        confirm=-1
    page=clampi(page,0,maxi(0,(rows.size()-1)/4))

func highlight()->int:
    if opened and tab!=2:return selection
    return d.active_id

func open(id:=-1):
    host._set_speed(0)
    tab=d.player_side
    opened=true
    confirm=-1
    selection=-1
    page=0
    _refresh()
    if id>0:choose(id)
    elif d.active_id>=0:choose(d.active_id)
    host.board._layout()
    host._sync()

func close():
    opened=false
    confirm=-1
    host.board._layout()
    host._sync()

func _travel(job:Dictionary):
    host.tracking=-1
    host.picked=false
    host.site=-1
    host.unit=-1
    host.world.pursue()
    host.dirty=true
    if not host.save_world():return
    host._set_speed(1 if host.world.pursuing else 0)
    host.notify("已接令，正在跟随任务目标" if host.world.pursuing else "已在任务区域，按 F6 部署")

func _trial(key:String):
    if host.draft.is_empty():return
    var job:Dictionary=d.find(selection)
    var s:int=host.world.nearest_site(host.point)
    host._set_speed(0)
    if key.begins_with("gen_") or key in ["crisis","new_truck"]:
        var id:int
        if key=="crisis":id=d.crisis(s,d.player_side)
        elif key=="new_truck":id=d.force("escort",s,1-d.player_side)
        else:id=d.force(key.trim_prefix("gen_"),s,d.player_side)
        if id<0:
            host.notify("暂无可用路线，请换一个据点")
            return
        if key=="new_truck":
            var c:int=d.find(id).convoy
            for j in d.jobs:
                if j.team==d.player_side and j.convoy==c:id=j.id
        last_trial=id
        choose(id)
        host.notify("任务就绪  /  "+d.find(id).title)
    elif job.is_empty():return
    elif key=="jump":
        host.world.chapter.cancel(host.world)
        if d.active_id>=0 and d.active_id!=selection:d.cancel()
        if d.active_id!=selection and not d.accept(selection):return
        host.world.player=host.world.sector.nearest(job.pos)
        host.world.route.clear()
        host.world.pursuing=false
        host.world.held_minutes=0
        host.tracking=-1
        host.atlas.reset_view()
        host.notify("已接单并转移，点保留局势后按 F6 部署")
    elif key in ["pass_job","fail_job"]:
        if d.resolve(job.id,key=="pass_job"):
            host.world.chapter.sync(host.world)
            host.world.pursuing=false
            host.world.route.clear()
            host.notify("推演裁定已生效，仅改变战局")
            last_trial=-1
            selection=-1
    host.dirty=true

func action(key:String):
    if key in ["jobs","orders"]:
        if opened:close()
        else:open()
        return
    if not opened:return
    if key=="back":
        close()
        return
    if key!="cancel":confirm=-1
    if not host.draft.is_empty():_trial(key)
    elif key in ["south","north","journal"]:
        tab=["south","north","journal"].find(key)
        selection=-1
        page=0
        _refresh()
    elif key in ["prev","next"]:
        page+=1 if key=="next" else -1
        if page>=0 and page*4<rows.size():selection=rows[page*4]
    elif key.begins_with("job"):
        var i:=page*4+int(key.right(1))
        if i<rows.size():choose(rows[i])
    else:
        var job:Dictionary=d.find(selection)
        if job.is_empty():return
        match key:
            "center":
                if host.atlas.zoom<=1.:host.atlas.zoom=1.55
                host.atlas.focus(job.pos)
            "accept":
                if host.world.chapter.job_id < -1:
                    host.notify("先在 H 主线档案中暂停当前行动")
                    return
                if d.active_id!=job.id and not d.accept(job.id):return
                if host.world.player.distance_to(job.pos)<=host.world.CONTACT and host.nearby.has("mission") and host.nearby.mission.id==job.id:
                    host.enter_battle()
                    return
                choose(job.id)
                _travel(job)
            "cancel":
                if confirm!=job.id:
                    confirm=job.id
                    host.notify("再次点击确认放弃，任务将交给前线部队")
                elif d.cancel():
                    host.world.chapter.sync(host.world)
                    host.world.pursuing=false
                    host.world.route.clear()
                    host._set_speed(0)
                    confirm=-1
                    host.dirty=true
                    host.save_world()
                    host.notify("已解除本队委托")
    host._sync()

func layout(ui):
    var x:float=ui.right.position.x+ui.pad
    var y:float=ui.right.position.y
    var w:float=ui.width
    var bottom:float=ui.bottom
    ui._put("back",x+w-73,y+9,73,33)
    if ui.trial:
        ui._pair("gen_support","gen_defense",y+105)
        ui._pair("gen_escort","gen_intercept",y+153)
        ui._pair("crisis","new_truck",y+201)
        ui._pair("pass_job","fail_job",y+382)
        ui._put("jump",x,y+434,w,44)
        ui._style("jump","gold",ui.GOLD)
        return
    for i in 3:ui._put(["south","north","journal"][i],x+i*(w+8.)/3.,y+62,(w-16.)/3.,34)
    for i in 4:
        var key:="job%d"%i
        ui._put(key,x,y+106+i*40,w,36)
        ui.buttons[key].add_theme_font_size_override("font_size",15)
    ui._pair("prev","next",y+269,31)
    ui._put("center",x,bottom-63,66,44)
    ui._put("cancel",x+73,bottom-63,72,44)
    ui._put("accept",x+152,bottom-63,w-152,44)
    ui._style("accept","gold",ui.GOLD)

func sync(ui):
    var count:=0
    for j in d.jobs:
        if j.team==d.player_side:count+=1
    ui.buttons.jobs.text="委托  %d    J"%count if d.active_id<0 else "执行中    J"
    if not opened:return
    _refresh()
    var job:Dictionary=d.find(selection)
    if ui.trial:
        for key in ["jump","pass_job","fail_job"]:ui.buttons[key].disabled=job.is_empty() or job.team!=d.player_side
        return
    for i in 3:
        var key:String=["south","north","journal"][i]
        ui._style(key,"gold" if i==tab else "plain",ui.GOLD if i==tab else ui.MUTED)
    for i in 4:
        var k:="job%d"%i
        var b:Button=ui.buttons[k]
        var idx:=i+page*4
        b.visible=tab!=2 and idx<rows.size()
        if not b.visible:continue
        var j:Dictionary=d.find(rows[idx])
        var prefix:String="执行" if j.id==d.active_id else j.priority
        b.text="%s    %s    /    %d 分"%[prefix,j.title,maxi(0,j.expires-host.sim.minute)]
        ui._style(k,"gold" if j.id==selection else "plain",ui.GOLD if j.id==selection else ui.WHITE)
    ui.buttons.prev.visible=tab!=2 and rows.size()>4
    ui.buttons.next.visible=ui.buttons.prev.visible
    ui.buttons.prev.disabled=page==0
    ui.buttons.next.disabled=(page+1)*4>=rows.size()
    ui.buttons.center.visible=tab!=2 and not job.is_empty()
    var active:bool=not job.is_empty() and selection==d.active_id
    ui.buttons.cancel.visible=tab==d.player_side and active
    ui.buttons.cancel.text="确认" if confirm==selection else "放弃"
    ui.buttons.accept.visible=tab==d.player_side and not job.is_empty()
    ui.buttons.accept.disabled=(not active and d.active_id>=0) or host.blocked
    ui.buttons.accept.text="接取并前往"
    if host.world.chapter.job_id < -1:ui.buttons.accept.text="请先暂停主线"
    elif active:
        ui.buttons.accept.text="参战部署   F6" if host.nearby.has("mission") else "跟随目标"
    elif d.active_id>=0:ui.buttons.accept.text="已有委托"

func draw(ui):
    var x:float=ui.right.position.x+ui.pad
    var y:float=ui.right.position.y
    var w:float=ui.width
    var end:=x+w
    var book:Dictionary=host.ledger.service
    ui._txt(x,y+34,"任务测试" if ui.trial else "作战委托",20)
    if not ui.trial:ui._txt(end-84,y+32,"信誉  %d"%book.reputation,15,ui.GOLD,2)
    ui._line(x,y+51,w)
    var j:Dictionary=d.find(selection)
    if ui.trial:
        var s:Dictionary=host.sim.sites[host.world.nearest_site(host.point)]
        ui._txt(x,y+85,"参考位置    /    "+s.name,16,ui.MUTED)
        ui._line(x,y+261,w)
        ui._txt(x,y+293,"待测委托" if j.is_empty() else j.title,19,ui.GOLD)
        if not j.is_empty():
            ui._txt(x,y+324,"%s    /    %d IP    /    剩余 %d 分钟"%[d.NAMES[j.team],j.pay,j.expires-host.sim.minute],15)
            ui._txt(x,y+352,"已接单" if d.active_id==selection else "选择上方类型以更换测试目标",15,ui.MUTED)
        ui._txt(x,y+513,"直接裁定只改变战局，无报酬。",15,ui.MUTED)
        ui._txt(x,y+540,"跳转接单后保留局势，按 F6 实战。",15,ui.GOLD)
        return
    if tab==2:
        ui._txt(x,y+129,"本队记录    /    完成 %d    未完成 %d"%[book.wins,book.failed],16,ui.GOLD)
        for i in mini(5,book.recent.size()):ui._txt(x,y+162+30*i,book.recent[i],15,ui.WHITE,0,false,w)
        if book.recent.is_empty():ui._txt(x,y+167,"暂无实战委托记录",15,ui.MUTED)
        ui._line(x,y+311,w)
        ui._txt(x,y+347,"战区任务动态",17)
        for i in mini(d.history.size(),floori((ui.right.size.y-373)/28.)):
            ui._txt(x,y+382+28*i,d.history[-1-i],15,ui.MUTED,0,false,w)
        return
    if j.is_empty():
        ui._txt(x,y+161,"暂无委托，请继续推进战区时间。",16,ui.MUTED)
        return
    ui._line(x,y+312,w)
    ui._txt(x,y+345,j.title,19,ui.GOLD if tab==d.player_side else ui.TEAM[tab],0,false,w-65)
    ui._txt(end,y+344,"%d IP"%j.pay,16,ui.WHITE,2)
    var lines:PackedStringArray=j.desc.split("\n")
    for i in mini(2,lines.size()):ui._txt(x,y+375+i*23,lines[i],15,ui.MUTED,0,false,w)
    var forces:Dictionary=host.world.local_forces(j.pos,true)
    var dist:float=host.world.player.distance_to(j.pos)
    ui._stat(y+429,"预计参战","南方 %d 台    北方 %d 台"%[forces.blue,forces.red])
    ui._stat(y+456,"距本队","%.1f km    /    约 %d 分钟"%[dist,ceili(maxf(0.,dist-host.world.CONTACT)/.4)])
    if j.convoy>=0:
        var truck:Dictionary=host.world.convoy(j.convoy)
        ui._stat(y+483,"运输队  %02d"%j.convoy,"%d 补给    耐久 %d%%"%[truck.get("cargo",0),truck.get("hp",0)])
    else:
        ui._stat(y+483,"响应部队",host.sim.units[j.response].name if j.response>=0 else "等待支援")
    ui._txt(x,y+514,"+120 IP    "+EXTRA[j.kind],15,ui.GOLD,0,false,w)
    ui._txt(x,y+545,"敌方委托仅供观察" if tab!=d.player_side else "完成可获得 %d 点%s信誉"%[j.reputation,d.NAMES[j.team]],15,ui.MUTED)
