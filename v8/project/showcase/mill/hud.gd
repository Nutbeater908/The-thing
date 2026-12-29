extends Control
var world
var slate:Array=[]
var plan:=preload("res://showcase/mill/plan.png")
var face:=SystemFont.new()
const WHITE:=Color("e9eeef")
const HINT:=Color("c1d0d8")
const ORANGE:=Color("f0b271")
const PANEL:=Color("15222cdd")
func _ready():
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    mouse_filter=MOUSE_FILTER_IGNORE
func txt(x,y,s,p=19,c=WHITE):
    draw_string(face,Vector2(x,y),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,p,c)
func arrow(p:Vector2,a:float,r:float):
    var d:=Vector2(cos(a),sin(a))
    draw_circle(p,r+2.,Color("14242b"))
    draw_circle(p,r,Color("fafafa"))
    draw_circle(p,r*.67,Color("d76039"))
    draw_colored_polygon(PackedVector2Array([p+d*(r+13.),p+d*r*.64+d.orthogonal()*6.,p+d*r*.64-d.orthogonal()*6.]),Color("ffdf9b"))
func _draw():
    if not world:return
    # Recenter the authored map and overview on wider or taller windows.
    if world.full_map:draw_rect(Rect2(Vector2.ZERO,size),Color("0b151cef"))
    draw_set_transform(((size-Vector2(1440,810))*.5).round())
    var p:Vector3=world.rig.position
    if not slate.is_empty():
        draw_rect(Rect2(35,660,454,112),PANEL)
        draw_rect(Rect2(35,660,6,112),Color(slate[6]))
        txt(62,707,slate[4],25,Color(slate[6]))
        txt(62,746,slate[5],19,WHITE)
        return
    if world.full_map:
        draw_texture_rect(plan,Rect2(72,19,700,770),false)
        arrow(Vector2(72,19)+Vector2(p.x,p.z)*4.375,world.gaze,11.)
        txt(850,93,"钢厂   /   轧钢区",32)
        txt(850,144,"南门出发，经板坯堆场前往北门",22,HINT)
        for i in 3:
            var r=world.data.routes[i]
            txt(850,208+44*i,r.key+"    "+r.name,23,Color.from_string(r.color,WHITE))
        txt(850,356,"数字键可直接跳到检查点",19,ORANGE)
        for i in 7:txt(850,411+39*i,str(i+1)+"    "+world.data.spots[i][3],20)
        txt(850,743,"M    返回      G    地面引导线      O    鸟瞰",19,HINT)
    else:
        draw_rect(Rect2(24,21,363,50),PANEL)
        var name:String="南门"
        if p.z<15:name="北门  ·  已抵达" if absf(p.x-80.)<10. else "北侧厂区"
        elif p.z<35.:name="发运场"
        elif p.z>151.:name="南门"
        elif p.z>123.:name="板坯堆场"
        elif p.x<53.:name="铁路装卸区"
        elif p.x>113.:name="检修库" if p.z>91. else "检修高台" if p.y>0 else "罐区"
        elif p.z>44. and p.z<114.:name="轧制大厅"
        else:name="厂间通道"
        txt(41,54,"轧钢区   /   "+name,20)
        txt(266,54,"+ %.1f m"%p.y,19,ORANGE)
        draw_rect(Rect2(509,21,422,50),PANEL)
        draw_rect(Rect2(509,21,4,50),ORANGE)
        txt(532,54,world.rig.gait_label(),19,ORANGE)
        draw_rect(Rect2(1165,21,251,50),PANEL)
        txt(1182,54,"驾驶舱" if world.view==1 else ("俯瞰" if world.view==2 else "第三人称"),18)
        txt(1301,54,"%.2f m/s"%world.rig.drive.length(),21,ORANGE)
        if world.debug:
            draw_rect(Rect2(24,82,810,40),PANEL)
            txt(41,109,world.look.telemetry(world),18,HINT)
        elif world.look.free or world.look.returning:
            txt(1180,105,"自由观察" if world.look.free else "回正",20,ORANGE)
        draw_rect(Rect2(24,753,1392,42),PANEL)
        if world.view==2:
            txt(42,781,"鼠标旋转    滚轮缩放       F  屋顶       G  路线       M  平面图       1–7  跳转       O  回到机体       H  隐藏界面")
        else:
            txt(42,781,"WASD  移动     C  自由观察     Tab  视角     V  远近     1–7  跳转     M  平面图     O  鸟瞰     J  参数     F6  堆场     H  隐藏     Esc  释放鼠标")
        if not world.captured:
            draw_rect(Rect2(558,74,335,51),PANEL)
            txt(579,109,"点击画面继续，Esc 退出",24)
