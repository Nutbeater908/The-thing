extends "press_type.gd"
## Both pages use a snapshot of the committed ledger entry.
const STAMPS=[preload("kit/seal-0/seal_0.png"),preload("kit/seal-2/seal_2.png")]
const BLACK=Color("29241b")
const FAINT=Color("594e3c")
const RUST=Color("862c1e")
const TITLES=["战 后 报 告","工业点结算凭证","战场回收联单"]
const ENG=["AFTER ACTION REPORT","SETTLEMENT VOUCHER","RECOVERY MANIFEST"]

var host
var kick:=0.

func _draw():
    if host==null or host.data.is_empty():return
    var i:int=host.page
    var d:Dictionary=host.data
    crest(Vector2(84,75))
    stamp(124,69,"北 河 战 区    /    机 动 分 队",18,RUST,bold)
    stamp(125,94,"BEIHE   ·   FIELD COMMAND",15,RUST,digits)
    stamp(698,68,["战报","结算","回收"][i],17,FAINT,bold,2)
    stamp(698,94,"№  "+d.operation,21,RUST,digits,2)
    line(58,108,640,RUST,2.6)
    line(58,114,640,RUST)
    stamp(378,159,TITLES[i],36,BLACK,bold,1)
    stamp(378,184,ENG[i],16,FAINT,digits,1)
    line(58,198,640,BLACK,1.6)
    stamp(60,225,"地点   "+str(d.location).left(10),18,BLACK)
    stamp(378,225,d.affiliation+"   /   07",18,BLACK,serif,1)
    stamp(696,225,"行动号   "+d.operation,18,BLACK,serif,2)
    line(58,239,640,BLACK)
    if i==0:_report(d)
    elif i==2:_manifest(d)
    else:_settlement(d)
    line(58,591,640,BLACK,1.6)
    stamp(60,628,"交接单位",17,FAINT)
    stamp(157,628,"战区作战科" if i==0 else "战区军需处",20,BLACK,bold)
    stamp(60,668,"随附单据",17,FAINT)
    stamp(157,668,"HS-17    战场回收联单" if i==0 else "ZB-04    战后报告",18,BLACK,digits)
    if host.stamped:
        var image:Texture2D=STAMPS[i%2]
        var extent:Vector2=image.get_size()*((111. if i%2==0 else 186.)/image.get_width())
        draw_set_transform(Vector2(591,643),[-.15,-.085][i%2],Vector2.ONE*(1.+kick*.075))
        draw_texture_rect(image,Rect2(-extent*.5,extent),false,Color(1.,.93,.89))
        draw_set_transform(Vector2.ZERO)
    else:
        stamp(592,650,"印  鉴",18,FAINT,serif,1)
    line(58,702,640,FAINT)
    stamp(60,728,"行动档案    /    分队存查",16,FAINT)
    stamp(696,728,"%d / 2"%(i+1) if i!=2 else "%d / %d"%[host.annex+1,d.leaves],16,FAINT,digits,2)

func _grid(y:float,cols:Array,titles:Array,rows:Array,step:int):
    var h:=32+rows.size()*step
    draw_rect(Rect2(58,y,640,32),Color(BLACK,.085))
    for x in cols:draw_line(Vector2(x,y),Vector2(x,y+h),FAINT,.98,true)
    for k in titles.size():
        stamp((cols[k]+cols[k+1])*.5,y+22,titles[k],18,BLACK,bold,1)
    line(58,y,640,BLACK,1.55)
    line(58,y+32,640,BLACK,1.2)
    for r in rows.size():
        var top:=y+32+r*step
        var mid:=top+step*.5+7.
        for j in titles.size():
            var cell:String=rows[r][j]
            var money:bool=host.page==1 and j==3
            var color=RUST if money and cell.begins_with("−") else BLACK
            var x:float=cols[j+1]-19 if money else (cols[j]+cols[j+1])*.5
            stamp(x,mid,cell,19 if j!=2 or host.page==0 else 17,color,digits if money or cell.is_valid_int() else serif,2 if money else 1)
        line(58,top+step,640,FAINT,.85)
    line(58,y+h,640,BLACK,1.55)

func _manifest(d:Dictionary):
    var rows=[]
    var start:int=host.annex*host.PER_PAGE
    stamp(60,267,"移交  %d  处     /     机炮  %d  门"%[d.marks.size(),d.guns],20,BLACK,bold)
    for n in range(start,mini(start+host.PER_PAGE,d.marks.size())):
        var m=d.marks[n]
        var item=host.Supply.find(m.item) if m.item!="" else null
        var nameplate:String="本队拖救" if m.owner=="player" else (item.short_name+" ×1" if item else "回收物资")
        rows.append(["%02d"%(n+1),host.SIDE[m.owner],nameplate,"维修抵扣" if m.owner=="player" else signed(m.ip)+" IP"])
    if rows.is_empty():rows.append(["—","—","无回收记录","—"])
    _grid(285,[58,137,274,532,698],["序号","归属","类别","结算"],rows,36)

func _report(d:Dictionary):
    stamp(60,276,str(d.reason).left(24),20,BLACK,bold)
    draw_rect(Rect2(555,248,141,38),RUST,false,1.75)
    stamp(625,275,"战果   "+d.result,20,RUST,bold,1)
    stamp(60,315,"交战用时  "+d.duration,19,BLACK,digits)
    stamp(695,315,"据点积分    我方 %02d   /   敌方 %02d"%d.score,19,BLACK,digits,2)
    var rows=[]
    for side in ["player","ally","enemy"]:
        var lost:int=d.losses[side]
        var secured:int=d.tagged[side]
        rows.append([host.SIDE[side],str(int(d.deployed[side])) if d.deployed[side]>=0 else "—",str(lost),str(secured),str(maxi(0,lost-secured))])
    _grid(335,[58,192,315,440,568,698],["归属","出动","失能","移交","留置"],rows,39)
    stamp(60,521,"本队记录",18,FAINT,bold)
    stamp(169,521,d.roster_note,19,BLACK)
    stamp(60,564,"战场清扫",18,FAINT,bold)
    var text:="未移交残骸，本场无回收物资。"
    if not d.marks.is_empty():
        text="清扫队接收 %d 处，回收机炮 %d 门。"%[d.marks.size(),d.guns]
    stamp(169,564,text,19,BLACK)

func _settlement(d:Dictionary):
    stamp(60,268,"分队收支明细",21,BLACK,bold)
    stamp(696,268,"单位   工业点  IP",17,FAINT,serif,2)
    # The net repair is charged exactly once. The basis explains the credit
    # without separating it into a second source of income.
    var rows=[
        ["01","出动津贴","本场出动",signed(d.base)],
        ["02","战果奖励",d.result,signed(d.bonus-d.objective)],
        ["03","据点奖励","我方积分  %d"%d.score[0],signed(d.objective)],
        ["04","清扫回收","敌机 %d 台   友军 %d 台"%[d.tagged.enemy,d.tagged.ally],signed(d.salvage)],
        ["05","实付维修","整修 %d   抵扣 %d"%[d.gross_repair,d.discount],signed(-d.paid_repair)]]
    if d.has("task_pay"):
        rows[1]=["02","任务报酬",d.result,signed(d.task_pay)]
        rows[2]=["03","绩效奖励","声望  +%d"%d.standing,signed(d.objective)]
    _grid(282,[58,134,306,550,698],["序号","款项","核算依据","收支"],rows,38)
    stamp(60,541,"本场净收入",22,BLACK,bold)
    stamp(695,542,signed(d.net)+" IP",29,RUST,digits,2)
    stamp(60,578,"战前余额    %d IP"%d.opening,18,BLACK,digits)
    stamp(695,578,"签收余额    %d IP"%d.balance,20,BLACK,digits,2)

func signed(n:int)->String:
    return ("+%d"%n if n>0 else ("−%d"%abs(n) if n<0 else "0"))
