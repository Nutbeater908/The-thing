extends Control
## 移交清扫队。只登记本场残骸，工业点与装备由结算统一入账。
const Catalog=preload("res://parts/catalog.tres")
const UI=preload("res://showcase/battle/deployment.gd")
const REACH:=22.
const PERIMETER:=25.
const HOLD:=.6
const PAY:={"player":0,"enemy":35,"ally":15}
const CREDIT:=preload("ledger.gd").RECOVERY_CREDIT
const SIDE:={"player":"本队","enemy":"敌军","ally":"友军"}
const COLORS:={"player":UI.UNIT_COLOR,"enemy":UI.RED,"ally":UI.BLUE}
const ROWS:=8
var battle
var map_open:=false
var buttons:Dictionary={}
var _tags:Dictionary={}
var _target:=-1
var _held:=0.
var _hint:=""
var _distance:=0.
var _manifest:Array[int]=[]
var _page:=0
var _rows:Dictionary={}
var _pins:Dictionary={}
var _hover:=-1
var _area:Rect2
var _chart:Rect2
var _region:Rect2
var _table:Rect2
var _scale:=1.
var _sites:Array=[]
var _face:=SystemFont.new()
var _digits:=SystemFont.new()

func setup(b):
    battle=b
    _face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    _digits.font_names=PackedStringArray(["Bahnschrift","Consolas","Microsoft YaHei"])
    _digits.font_weight=620
    theme=UI.STATION
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    for row in b.data.objects:
        if row[7] in ["floor","solid","tank","north","south","deck","edge"] and row[6]!="ground":
            _sites.append(row)
    _button("prev","上一页",_turn.bind(-1))
    _button("next","下一页",_turn.bind(1))
    _button("all","全部标记",mark_all)
    _button("drive","继续驾驶   M",b.drive_salvage)
    _button("finish","结束清扫并结算",b.finish_salvage)
    buttons.finish.theme_type_variation=&"PrimaryButton"
    buttons.finish.add_theme_color_override("font_color",UI.GOLD)
    resized.connect(_layout)
    close_map()

func _button(key:String,title:String,action:Callable):
    var btn:=Button.new()
    btn.name=key
    btn.text=title
    btn.focus_mode=FOCUS_NONE
    btn.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    btn.add_theme_font_size_override("font_size",15 if key in ["prev","next"] else 17)
    btn.pressed.connect(action)
    add_child(btn)
    buttons[key]=btn

func _available(uid:int)->bool:
    if not battle.units.has(uid):return false
    var t:Dictionary=battle.units[uid]
    return t.disabled and t.wreck!=null and battle.op.roster[uid].owner in PAY

func _position(uid:int)->Vector3:
    return battle.units[uid].wreck.hull.global_position

func _safe(uid:int)->bool:
    if battle.op.result=="胜利":return true
    var origin:=_position(uid)
    for other in battle.field.walkers:
        if other.team==0 or other.disabled:continue
        var d:Vector3=other.node.position-origin
        if d.x*d.x+d.z*d.z<=PERIMETER*PERIMETER:return false
    return true

func _record(uid:int)->Dictionary:
    var t:Dictionary=battle.units[uid]
    var owner:String=battle.op.roster[uid].owner
    var part:=""
    if owner=="enemy" and t.gun and t.gun.cfg:
        var dmg:Dictionary=t.node.armor.damage
        # 每具残骸仍只结算一件，按现有侧别检查炮身与弹链。
        for side in ["R","L"]:
            if not t.gun.guns.has(side):continue
            var suffix:="" if side=="R" else "_L"
            var item=t.gun.guns[side].cfg
            if dmg.get("GUN"+suffix,0)==0 and dmg.get("BELT"+suffix,0)==0 and Catalog.matches(item.part_id,Catalog.PORT if side=="R" else Catalog.LEFT_PORT):
                part=item.part_id
                break
    return {"uid":uid,"owner":owner,"ip":PAY[owner],"item":part,"secured":_safe(uid),
        "credit":CREDIT if owner=="player" else 0}

func records()->Array:
    var list:=[]
    for uid in _tags:
        if _available(uid):list.append(_record(uid))
    return list

func _aimed()->int:
    var id:int=battle.current_id
    if not battle.captured or battle.paused or not battle.units.has(id):return -1
    if battle.op.result not in ["","胜利"]:return -1
    var unit:Dictionary=battle.units[id]
    if unit.disabled:return -1
    var cam:Camera3D=battle.cam
    var idx:int=unit.gun.idx
    var shot:Dictionary=battle.field.ray(cam.global_position,-cam.global_basis.z,80.,idx)
    if not shot.has("debris"):return -1
    var uid:int=battle.field.walkers[shot.debris].uid
    if not _available(uid):return -1
    var to_hull:Vector3=_position(uid)-unit.node.position
    _distance=Vector2(to_hull.x,to_hull.z).length()
    # 第三人称镜头能越过矮墙，还需从驾驶舱复核一次。
    var eyes:Vector3=unit.node.eyes
    var d:Vector3=shot.point-eyes
    var check:Dictionary=battle.field.ray(eyes,d.normalized(),d.length()+.1,idx)
    var visible_hit:bool=not check.hit or check.get("debris",-1)==shot.debris
    _hint=""
    if not visible_hit:_hint="视线受阻"
    elif _distance>REACH:_hint="接近至 %d m 内"%int(REACH)
    elif not _safe(uid):_hint="周边 %d m 有敌机"%int(PERIMETER)
    return uid

func mark(uid:int)->bool:
    if _tags.has(uid) or not _available(uid):return false
    if map_open:
        if battle.op.result!="胜利":return false
    elif _aimed()!=uid or not _hint.is_empty():return false
    _tags[uid]=true
    _held=0.
    if map_open:_sync()
    queue_redraw()
    return true

func mark_all():
    if not map_open or battle.op.result!="胜利":return
    for uid in _manifest:mark(uid)

func tick(dt:float):
    advance_scan(minf(.2,dt),Input.is_key_pressed(KEY_E))

func advance_scan(dt:float,held:bool):
    if map_open:return
    var id:=-1 if battle.hidden else _aimed()
    if id!=_target:
        _held=0.
        _target=id
    visible=id>=0 or (battle.op.result=="胜利" and battle.captured and not battle.hidden)
    if not visible:return
    if id<0 or _tags.has(id) or not _hint.is_empty() or not held:
        _held=0.
    else:
        _held+=maxf(dt,0.)
        if _held>=HOLD-1e-6:mark(id)
    queue_redraw()

func open_map():
    if battle.op.result!="胜利":return
    _manifest.clear()
    for uid in battle.units:
        if _available(uid):_manifest.append(uid)
    _manifest.sort()
    _held=0.
    _target=-1
    _hover=-1
    _page=0
    map_open=true
    mouse_filter=MOUSE_FILTER_STOP
    show()
    _layout()

func close_map():
    map_open=false
    mouse_filter=MOUSE_FILTER_IGNORE
    for btn in buttons.values():btn.hide()
    _held=0.
    _target=-1
    hide()

func _pages()->int:
    return maxi(1,ceili(float(_manifest.size())/ROWS))

func _turn(step:int):
    _page=clampi(_page+step,0,_pages()-1)
    _hover=-1
    _sync()

func _sync():
    _rows.clear()
    var h:=floorf((_table.size.y-182)/ROWS)
    for n in ROWS:
        var i:=_page*ROWS+n
        if i>=_manifest.size():break
        _rows[_manifest[i]]=Rect2(_table.position+Vector2(15,104+n*h),Vector2(_table.size.x-30,h-4))
    buttons.prev.disabled=_page==0
    buttons.next.disabled=_page==_pages()-1
    buttons.drive.disabled=not battle.can_drive_salvage()
    buttons.all.disabled=_manifest.size()==_tags.size()
    queue_redraw()

func _place(key:String,r:Rect2):
    var btn:Button=buttons[key]
    btn.position=r.position.round()
    btn.size=r.size.round()
    btn.show()

func _layout():
    if not map_open:return
    var span:=Vector2(minf(size.x-48.,1496.),minf(size.y-30.,966.))
    _area=Rect2(((size-span)*.5).round(),span)
    var h:=span.y-155.
    _chart=Rect2(_area.position+Vector2(0,76),Vector2(minf(span.x*.46,h),h))
    _table=Rect2(_chart.end.x+16,_chart.position.y,_area.end.x-_chart.end.x-16,h)
    var dims:=Vector2(battle.data["size"][0],battle.data["size"][1])
    _scale=minf((_chart.size.x-60.)/dims.x,(h-64.)/dims.y)
    _region=Rect2((_chart.get_center()-dims*_scale*.5).round(),dims*_scale)
    _place("prev",Rect2(_table.position.x+15,_table.end.y-55,90,38))
    _place("next",Rect2(_table.position.x+180,_table.end.y-55,90,38))
    _place("all",Rect2(_table.end.x-176,_table.end.y-58,160,44))
    _place("drive",Rect2(_area.position.x,_area.end.y-56,190,48))
    _place("finish",Rect2(_area.end.x-210,_area.end.y-56,210,48))
    _pins.clear()
    for uid in _manifest:
        _pins[uid]=_label_position(_project(_position(uid)))
    _sync()

func _project(at:Vector3)->Vector2:
    return _region.position+Vector2(at.x,at.z)*_scale

# Keep the measured wreck coordinates under a leader line when badges overlap.
func _label_position(origin:Vector2)->Vector2:
    for ring in range(1,12):
        for j in 16:
            var p:Vector2=(origin+Vector2.RIGHT.rotated(j*TAU/16.-.55)*ring*23.).round()
            if not _region.grow(-14.).has_point(p):continue
            var free:=true
            for used in _pins.values():
                if Rect2(Vector2(used)-Vector2(31,26),Vector2(62,52)).has_point(p):
                    free=false
                    break
            if free:return p
    return origin

func _pick(p:Vector2)->int:
    for uid in _rows:
        if _rows[uid].has_point(p):return uid
    for uid in _pins:
        if Rect2(_pins[uid]-Vector2(15,12),Vector2(30,24)).has_point(p):return uid
    var best:=-1
    var near:=9.
    for uid in _pins:
        var dist:=p.distance_to(_project(_position(uid)))
        if dist<near:
            near=dist
            best=uid
    return best

func _gui_input(e:InputEvent):
    if not map_open:return
    if e is InputEventMouseMotion:
        var hit:=_pick(e.position)
        if hit!=_hover:
            _hover=hit
            queue_redraw()
    elif e is InputEventMouseButton and e.pressed:
        if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            _turn(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
        elif e.button_index==MOUSE_BUTTON_LEFT:
            var uid:=_pick(e.position)
            if uid<0:return
            _page=floori(float(_manifest.find(uid))/ROWS)
            _sync()
            mark(uid)

func _txt(p:Vector2,s:String,px:=16,col:=UI.FG,align:=0,digits:=false):
    var f:=_digits if digits else _face
    if align:p.x-=f.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.)
    draw_string(f,p.round(),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _model(uid:int)->String:
    var t:Dictionary=battle.units[uid]
    var gun:String=t.node.armor.build.weapon_label()
    return gun+"   /   "+t.node.armor.build.armor.short_name

func _value(row:Dictionary)->String:
    if row.owner=="player":return "维修抵扣  %d IP"%row.credit
    if row.owner=="ally":return "协作奖励  +%d IP"%row.ip
    return "+%d IP     %s"%[row.ip,"机炮 × 1" if row.item!="" else "仅材料"]

func _draw():
    if not battle:return
    if not map_open:
        _draw_prompt()
        return
    draw_rect(Rect2(Vector2.ZERO,size),UI.INK)
    for x in range(0,int(size.x),48):
        draw_line(Vector2(x,0),Vector2(x,size.y),Color("111b1e"))
    for panel in [_chart,_table]:
        draw_rect(panel,UI.PLATE)
        draw_rect(panel,UI.LINE,false)
        for p in [panel.position,panel.end]:
            var step:=1 if p==panel.position else -1
            draw_line(p,p+Vector2(step*14,0),UI.MUTE,2)
            draw_line(p,p+Vector2(0,step*14),UI.MUTE,2)
    var a:=_area.position
    draw_rect(Rect2(a+Vector2(0,10),Vector2(5,43)),UI.GOLD)
    _txt(a+Vector2(18,22),"02    /    RECOVERY",14,UI.MUTE,0,true)
    _txt(a+Vector2(16,54),"轧钢区   /   战场清扫",26)
    _txt(Vector2(_area.end.x,a.y+26),"战斗胜利    /    全区停火",18,UI.UNIT_COLOR,2)
    _txt(Vector2(_area.end.x,a.y+53),"清扫队只回收已标记的残骸",15,UI.DIM,2)
    _draw_chart()
    _draw_table()
    var ip:=0
    var credit:=0
    var count:=0
    for row in records():
        ip+=row.ip
        credit+=row.credit
        if row.item!="":count+=1
    var x:=_area.get_center().x
    var y:=_area.end.y-26.
    _txt(Vector2(x,y),"预计回收     +%d IP          机炮   %d 门          维修抵扣   %d IP"%[ip,count,credit],18,UI.GOLD,1)

func _draw_prompt():
    if battle.op.result=="胜利":
        _txt(Vector2(size.x-27,110),"M    清扫地图    /    已标记 %d"%_tags.size(),17,UI.GOLD,2)
    if _target<0:return
    var r:=_record(_target)
    var tagged:=_tags.has(_target)
    var text:=_hint
    var tint:=UI.RED
    if tagged:
        text="已标记   /   区域安全" if r.secured else "已标记   /   敌机接近，暂缓回收"
        tint=UI.UNIT_COLOR if r.secured else UI.RED
    elif _hint.is_empty():
        text="安全    /    按住 E 标记"
        tint=UI.GOLD
    var p:=(Vector2(size.x*.5-234.,size.y-206.)).round()
    draw_rect(Rect2(p,Vector2(468,77)),Color("0c1316e6"))
    draw_rect(Rect2(p,Vector2(3,77)),COLORS[r.owner])
    _txt(p+Vector2(17,27),"%s残骸    /    %s"%[SIDE[r.owner],_model(_target)],16,COLORS[r.owner])
    _txt(p+Vector2(450,27),"%.1f m"%_distance,17,UI.FG,2,true)
    _txt(p+Vector2(17,58),text,16,tint)
    _txt(p+Vector2(450,58),_value(r),16,UI.FG,2)
    if _held>0.:draw_rect(Rect2(p+Vector2(0,74),Vector2(468*_held/HOLD,3)),UI.GOLD)

func _draw_table():
    var a:=_table.position
    var end:=_table.end
    _txt(a+Vector2(20,34),"残骸清单",21)
    _txt(Vector2(end.x-22,a.y+34),"已标记    %02d  /  %02d"%[_tags.size(),_manifest.size()],18,UI.GOLD,2)
    _txt(a+Vector2(20,62),"点击地图编号或清单行进行标记。只有机炮和弹链均完好才能整件回收。",15,UI.DIM)
    var cols:=[a.x+26,a.x+78,a.x+150,a.x+_table.size.x*.52,end.x-30]
    var labels:=["编号","来源","机炮  /  装甲","回收内容","状态"]
    for j in cols.size():
        _txt(Vector2(cols[j],a.y+91),labels[j],14,UI.MUTE,2 if j==4 else 0)
    if _manifest.is_empty():_txt(_table.get_center(),"战区内没有可回收的残骸",17,UI.DIM,1)
    for uid in _rows:
        var box:Rect2=_rows[uid]
        var row:=_record(uid)
        var tagged:=_tags.has(uid)
        var shade:=UI.UNIT_COLOR if tagged else UI.GOLD
        var y:=box.get_center().y+6
        draw_rect(box,Color("364344") if _hover==uid else UI.FILL)
        draw_rect(Rect2(box.position,Vector2(3,box.size.y)),COLORS[row.owner])
        _txt(Vector2(cols[0],y),"%02d"%(uid+1),17,UI.FG,0,true)
        _txt(Vector2(cols[1],y),SIDE[row.owner],16,COLORS[row.owner])
        _txt(Vector2(cols[2],y),_model(uid),16)
        _txt(Vector2(cols[3],y),_value(row),16)
        _txt(Vector2(cols[4],y),"已标记" if tagged else "待标记",16,shade,2)
    _txt(Vector2(a.x+142,end.y-30),"%d / %d"%[_page+1,_pages()],16,UI.DIM,1,true)

func _draw_chart():
    draw_rect(_region,UI.MAP_BG)
    for row in _sites:
        var dims:=Vector2(row[2],row[3])*_scale
        var p:=_region.position+Vector2(row[0],row[1])*_scale
        var box:=Rect2(p-dims*.5,dims).intersection(_region)
        if not box.has_area():continue
        match row[7]:
            "tank":
                var r:=minf(dims.x,dims.y)*.5
                draw_circle(p,r,Color("566569"))
                draw_circle(p,r,UI.MUTE,false,1.,true)
                draw_circle(p,r*.6,UI.LINE,false,1.,true)
            "solid":
                draw_rect(box,Color("54666b") if row[5]>3. else Color("415357"))
                draw_rect(box,UI.MUTE,false)
                if minf(dims.x,dims.y)>18:draw_rect(box.grow(-4),UI.LINE,false)
            _:draw_rect(box,Color("37474c") if row[6]=="road" else Color("2f3f44"))
    var color:=Color(.65,.77,.78,.14)
    for i in 9:
        var x:=_region.position.x+_region.size.x*i/8.
        var y:=_region.position.y+_region.size.y*i/8.
        draw_line(Vector2(x,_region.position.y),Vector2(x,_region.end.y),color)
        draw_line(Vector2(_region.position.x,y),Vector2(_region.end.x,y),color)
        if i==8:continue
        _txt(Vector2(x+_region.size.x/16.,_region.position.y-8),String.chr(65+i),14,UI.MUTE,1,true)
        _txt(Vector2(_region.position.x-15,y+_region.size.y/16.+5),str(i+1),14,UI.MUTE,1,true)
    var center:=_project(battle.objective)
    draw_circle(center,battle.radius*_scale,Color(UI.GOLD,.12))
    draw_circle(center,battle.radius*_scale,Color(UI.GOLD,.65),false,1.5,true)
    _txt(_region.end+Vector2(0,22),"N  ↑",15,UI.DIM,2)
    var origin:=Vector2(_region.position.x,_region.end.y+16)
    draw_line(origin,origin+Vector2(_scale*20.,0),UI.MUTE,2.)
    _txt(origin+Vector2(_scale*20.+10,6),"20 m",14,UI.MUTE,0,true)
    for uid in _pins:
        var spot:=_project(_position(uid))
        var tint:Color=COLORS[battle.op.roster[uid].owner]
        draw_line(spot,_pins[uid],UI.INK,3.,true)
        draw_line(spot,_pins[uid],tint,1.4,true)
        draw_circle(spot,5,UI.INK)
        draw_circle(spot,3,tint)
    for uid in _pins:
        var p:Vector2=_pins[uid]
        var tag:=Rect2(p-Vector2(14,11),Vector2(28,22))
        var done:=_tags.has(uid)
        var tint:=UI.UNIT_COLOR if done else UI.GOLD
        draw_rect(tag,tint if done else UI.INK)
        draw_rect(tag,tint,false,1.5)
        if _hover==uid:draw_rect(tag.grow(3),UI.FG,false,1.5)
        _txt(p+Vector2(0,6),"%02d"%(uid+1),16,UI.INK if done else tint,1,true)

