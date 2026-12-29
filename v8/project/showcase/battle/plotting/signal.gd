extends Control
## Native phosphor signal. One 16x16 dot matrix, no bitmap screenshots.
const Type=preload("../../bay/console/instruments/library/zs6/dot_type.gd")
var font=Type.new()
var host
const WHITE=Color.WHITE
const PALE=Color(.72,.72,.72)
func put(x,y,s,c:=WHITE,align:=0):
    var w=font.measure(s,24)
    if align:x-=w*(.5 if align==1 else 1.)
    font.write(self,Vector2(x,y),s,24,c)

func scan(y):
    draw_line(Vector2(28,y),Vector2(size.x-28,y),PALE,1.5)

func _draw():
    if not host or host.selected<0:return
    var op=host.op
    var mission=op.mission
    var row=op.roster[host.selected]
    var ongoing=host.scene.started
    var title=op.objective_name+"争夺" if not mission else mission.title
    var order:="独占 A 区 %d 秒"%op.rules.capture_time
    order+="  多数半速" if op.rules.majority_capture else "夺取据点"
    var text=[order,"留守计分  先达 %d 分获胜"%op.goal]
    var state="A  /  中立"
    if mission:
        state=mission.status()
        text=brief(mission)
    elif op.contested:state="A  /  争夺"
    elif op.holder>=0:state="A  /  "+("我方" if op.holder==0 else "敌方")
    draw_rect(Rect2(28,25,65,29),WHITE)
    put(36,49,"OPS ",Color.BLACK)
    put(106,49,title)
    put(402,49,state,PALE,2)
    scan(64)
    if op.result!="":
        put(29,98,"行动结束   "+op.result)
        put(29,134,op.reason)
    elif ongoing:
        if mission:
            put(29,98,mission.objective())
            put(29,134,mission.detail().replace("运输车耐久","耐久").replace("    /    "," / "))
        else:
            put(29,98,"我方 %02d    :    %02d 敌方"%[op.score[0],op.score[1]])
            put(29,134,"控制进度  %d%%  /  %d 分"%( [absf(op.progress)*100.,op.goal] ))
    else:
        put(29,98,text[0])
        put(29,134,text[1])
    scan(152)
    if row.status in ["active","disabled"] and host.scene.units.has(row.id) and op.result=="":
        var rig=host.scene.units[row.id].node
        var armor=rig.armor
        put(29,187,"%02d 号机"%(row.id+1))
        put(402,187,armor.reason(),WHITE,2)
        for i in 3:
            var ready=[armor.can_fire(),armor.powered(),armor.can_move()][i]
            var state_label="正常" if ready else "离线"
            if ready:
                if i==0 and not armor.feed():state_label="断供"
                if i==1 and not armor.main_power():state_label="应急"
                if i==2 and (armor.broken("L") or armor.broken("R")):state_label="单髋"
            var y=226+i*35
            put(30,y,["武器","动力","行走"][i],PALE)
            put(400,y,state_label,WHITE,2)
            for j in 7:
                draw_rect(Rect2(211+j*15,y-16,10,15),WHITE if ready else PALE,ready)
        return
    for i in 4:put([29,188,273,403][i],187,[ "兵力","在场" if ongoing else "首批","预备","增援"][i],PALE,0 if i==0 else 2)
    for i in 3:
        var team=["player","ally","enemy"][i]
        var available=0
        var field=0
        for entry in op.roster:
            if entry.owner!=team:continue
            if not ongoing and i==0 and entry.status=="reserve" and host.plan.role[entry.id]!=host.Draft.HOLD:field+=1
            elif entry.status=="active" or (not ongoing and i>0 and entry.eta==0.):field+=1
            elif entry.status=="reserve":available+=1
        var t=op.next_support(team)
        var y=225+i*35
        put(30,y,["本队","友军","敌军"][i])
        put(175,y,"%02d"%field,WHITE,2)
        put(260,y,"%02d"%available,WHITE,2)
        put(402,y,"--:--" if t<0 or team=="player" else host._time(t),WHITE,2)

func brief(m):
    match m.kind:
        "escort":return ["护送运输车沿西道北上","抵达北端接收点前保护车辆"]
        "intercept":return ["敌运输车正沿西道南下","驶离南端前击毁运输车"]
        "support":return ["进 A 区清敌接应累计 8 秒","保住至少一台受困友军" if m.protected.size() else "击退来敌也可完成支援"]
        "defense":return ["守住 75 秒或击退来敌","敌方独占 18 秒防线失守"]
        "assault":return ["驱逐 A 区守军","本分队净空后累计驻守 12 秒"]
        _:return ["在 A 区清敌收容 4 秒","收容后本队留守 12 秒"]
