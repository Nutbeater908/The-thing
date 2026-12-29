extends RefCounted
## Separate from routine commissions. Both travel through the same map and sortie.
const LABELS={"dossier":"主线档案   H","cable":"电报","file":"履历","close_file":"返回",
    "advance":"接令","find_story":"定位","defer":"暂停行动","swap":"更换雇主","main_menu":"主菜单",
    "chapter0":"序章  报到","chapter1":"01  前线","chapter2":"02  特别运输","chapter3":"03  封存区",
    "chapter4":"04  异常残骸","chapter5":"尾声  未知信号","chapter6":"第一章完结",
    "invert":"切换阵营","fast":"触发并跳到目标","win_case":"裁定成功","lose_case":"裁定失利","expire":"合同到期"}
var host
var opened:=false
var tab:=0
var confirm:=false

func setup(t):
    host=t

func open(page:=0):
    if host.blocked:return
    host._set_speed(0)
    tab=page
    host.desk.opened=false
    confirm=false
    opened=true
    host.board._layout()
    host._sync()

func close():
    opened=false
    confirm=false
    host.board._layout()
    host._sync()

func _commit():
    host.dirty=true
    if host.draft.is_empty() and not host.save_world():return false
    host._sync()
    return true

func _depart():
    var w=host.world
    var c=w.chapter
    var old:String=w.encode()
    var message:String=c.begin(w)
    if c.active():
        host.tracking=-1
        host.picked=false
        host.unit=-1
        host.site=-1
        w.pursue()
        message="前往 "+c.target(w).title if w.pursuing else "分队已抵达，按 F6 部署"
    if not _commit():
        w.restore(old)
        host._sync()
        return
    host.notify(message)
    if c.active():
        close()
        host._set_speed(1 if w.pursuing else 0)

func _trial(key:String):
    var w=host.world
    var c=w.chapter
    if host.draft.is_empty():return
    host._set_speed(0)
    host.picked=false
    host.unit=-1
    host.site=-1
    host.tracking=-1
    if key.begins_with("chapter"):
        if w.dispatch.active_id>=0:w.dispatch.cancel()
        w.route.clear()
        w.pursuing=false
        c.jump(w,int(key.right(1)))
        host.notify("章节已定位  /  "+c.TITLES[c.stage])
    elif key=="invert":
        w.set_side(1-w.side)
        host.atlas.reset_view()
        host.notify("推演视角已切至"+w.NAMES[w.side])
    elif key=="expire":
        w.contract_end=w.sim.minute
        host.notify("推演合同已到期")
    elif key in ["fast","win_case","lose_case"]:
        if not c.active():
            if w.dispatch.active_id>=0:w.dispatch.cancel()
            host.notify(c.begin(w))
        var task:Dictionary=c.target(w)
        if not task.is_empty():
            w.route.clear()
            w.pursuing=false
            w.player=w.sector.nearest(task.pos)
            w.held_minutes=0
            host.atlas.reset_view()
            if key=="fast":host.notify("已到目标  /  保留局势后按 F6")
            else:
                var contact:Dictionary=w.encounter()
                if contact.has("mission") and contact.mission.has("story"):
                    var ok:bool=w.apply_battle({"campaign":contact,"result":"胜利" if key=="win_case" else "失利",
                        "elapsed":5.,"losses":{"ally":0,"enemy":0}})
                    host.notify("推演战果已写入，无报酬" if ok else "目标有变，重新选择章节")
    host.dirty=true
    host._sync()

func action(key:String):
    var w=host.world
    var c=w.chapter
    if key=="dossier":
        if opened:close()
        else:open()
        return
    if not opened:return
    if key!="swap":confirm=false
    if key=="close_file":
        close()
        return
    if not host.draft.is_empty():
        _trial(key)
        return
    match key:
        "cable","file":open(1 if key=="file" else 0)
        "main_menu":
            if host.save_world():
                host.switching=true
                host.get_tree().change_scene_to_file(host.Session.MENU)
        "find_story":
            var p:Vector2=c.brief(w).pos
            host.atlas.zoom=maxf(1.55,host.atlas.zoom)
            host.atlas.focus(p)
        "defer":
            c.cancel(w)
            _commit()
            host.notify("行动已暂停，可从本节重新出发")
        "advance":
            if host.nearby.get("mission",{}).has("story"):
                host.enter_battle()
            else:_depart()
        "swap":
            if not w.contract_block().is_empty():
                host.notify(w.contract_block())
                return
            if not confirm:
                confirm=true
                host.notify("换约会调往对方后方，原雇主信誉减 2，最低为 0")
            else:
                var old:String=w.encode()
                confirm=false
                if w.change_employer():
                    host.picked=false
                    host.unit=-1
                    host.site=-1
                    host.tracking=-1
                    if _commit():
                        host.atlas.reset_view()
                        host.notify("新合同已签署  /  "+w.NAMES[w.side])
                    else:w.restore(old)
    if not host.switching:host._sync()

func layout(ui):
    var x:float=ui.right.position.x+ui.pad
    var y:float=ui.right.position.y
    var width:float=ui.width
    var bottom:float=ui.bottom
    ui._put("close_file",x+width-73,y+9,73,33)
    if ui.trial:
        for i in 3:ui._pair("chapter%d"%(2*i),"chapter%d"%(2*i+1),y+110+49*i,41.)
        ui._pair("chapter6","invert",y+257)
        ui._put("fast",x,y+322,width,45)
        ui._style("fast","gold",ui.GOLD)
        ui._pair("win_case","lose_case",y+378)
        ui._put("expire",x,y+430,width,40)
        return
    ui._pair("cable","file",y+62,36.)
    if tab==0:
        ui._pair("find_story","defer",bottom-121)
        ui._put("advance",x,bottom-66,width,47)
        ui._style("advance","gold",ui.GOLD)
    else:
        ui._put("swap",x,bottom-121,width,41)
        ui._put("main_menu",x,bottom-66,width,47)

func sync(ui):
    var w=host.world
    var c=w.chapter
    ui.buttons.dossier.text="主线测试   H" if ui.trial else "主线档案   H"
    if not opened:return
    if ui.trial:
        for i in 7:ui._style("chapter%d"%i,"gold" if i==c.stage else "plain",ui.GOLD if i==c.stage else ui.WHITE)
        for key in ["win_case","lose_case"]:ui.buttons[key].disabled=c.stage not in [1,2,3,4]
        ui.buttons.fast.disabled=c.stage==6
        ui.buttons.fast.text="触发并跳到目标" if c.stage in [1,2,3,4] else "签收电报"
        ui.buttons.expire.disabled=w.role!="merc"
        return
    for i in 2:ui._style(["cable","file"][i],"gold" if i==tab else "plain",ui.GOLD if i==tab else ui.MUTED)
    if tab==0:
        ui.buttons.defer.disabled=not c.active()
        ui.buttons.find_story.disabled=c.stage not in [1,2,3,4]
        ui.buttons.advance.disabled=c.stage==6
        ui.buttons.advance.text="参战部署    F6" if host.nearby.get("mission",{}).has("story") else c.brief(w).action
    else:
        var reason:String=w.contract_block()
        ui.buttons.swap.disabled=reason!=""
        ui.buttons.swap.text=reason if reason!="" else ("确认换约    /    信誉 −2" if confirm else "转签"+w.NAMES[1-w.side]+"    /    信誉 −2")
        ui._style("swap","gold",ui.GOLD)

func _paragraph(ui,x:float,y:float,value:String,px:int,col:Color,spacing:int):
    var line:=""
    for ch in value:
        if ui.font.get_string_size(preload("res://content/words.gd").display(line+ch),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>ui.width-1:
            ui._txt(x,y,line,px,col)
            line=""
            y+=spacing
        line+=ch
    if line!="":ui._txt(x,y,line,px,col)

func draw(ui):
    var w=host.world
    var c=w.chapter
    var x:float=ui.right.position.x+ui.pad
    var y:float=ui.right.position.y
    var end:float=x+ui.width
    var b:Dictionary=c.brief(w)
    ui._txt(x,y+34,"主线测试" if ui.trial else "第一章    /    北河工业区",19)
    if ui.trial:
        ui._txt(x,y+86,"%s    /    %s"%[w.NAMES[w.side],b.title],18,ui.GOLD)
        ui._txt(x,y+509,"选择章节，跳到目标后保留局势。",16)
        ui._txt(x,y+540,"F6 进入实战。直接裁定无报酬。",15,ui.MUTED)
        return
    var affiliation:String=w.NAMES[w.side]+"  /  "+("雇佣兵" if w.role=="merc" else "正规军")
    if tab==0:
        ui._txt(x,y+141,"第 %d 节"%c.stage if c.stage in [1,2,3,4] else "档案" if c.stage==6 else "尾声" if c.stage==5 else "序章",15,ui.GOLD)
        ui._txt(end,y+141,affiliation,15,ui.TEAM[w.side],2)
        for i in 6:ui._line(x+i*ui.width/6.,y+157,ui.width/6.-5,ui.GOLD if i<=c.stage else ui.EDGE,3)
        ui._txt(x,y+205,b.title,26)
        ui._txt(x,y+238,"发报    /    "+b.sender,15,ui.MUTED)
        _paragraph(ui,x,y+281,b.body,17,ui.WHITE,26)
        ui._line(x,y+421,ui.width)
        ui._txt(x,y+451,"当前目标",15,ui.MUTED)
        _paragraph(ui,x,y+482,b.goal,16,ui.GOLD,24)
    else:
        ui._txt(x,y+137,affiliation,18,ui.TEAM[w.side])
        ui._stat(y+177,"南方信誉  /  北方信誉","%d    /    %d"%w.standings)
        ui._stat(y+211,"分队出击","%d 次"%host.ledger.sorties)
        ui._stat(y+245,"行动证物",c.evidence if c.evidence!="" else "无",ui.GOLD)
        ui._line(x,y+266,ui.width)
        ui._txt(x,y+299,"行动记录",17)
        if c.history.is_empty():ui._txt(x,y+336,"待报到",16,ui.MUTED)
        for i in c.history.size():ui._txt(x,y+333+i*29,c.history[-1-i],15,ui.WHITE if i==0 else ui.MUTED,0,false,ui.width)
