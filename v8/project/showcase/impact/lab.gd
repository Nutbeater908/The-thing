extends CanvasLayer
## Available only under --range --impact-lab. Inject a contact into the range's
## ordinary resolution queue. The equipped plates and AP / test cartridge decide.
var site
var field
var pending:=0
var until_next:=0.
var hint:=Label.new()

func _ready():
    site=get_parent()
    field=site.cannon.field
    field.zoom=false
    field.xray=false
    layer=9
    add_child(hint)
    hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
    hint.text="受击试验     1  正面     2  左髋斜擦     3  顶板     4  右髋     5  三连击     6  后板     R  重置"
    hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    hint.grow_horizontal=Control.GROW_DIRECTION_BOTH
    hint.position.y=138.
    hint.add_theme_font_size_override("font_size",16)
    hint.add_theme_color_override("font_color",Color("f4d194"))
    hint.add_theme_color_override("font_outline_color",Color("0c141a"))
    hint.add_theme_constant_override("outline_size",6)
    DisplayServer.window_set_title("THE THING    /    装甲受击试验    ·    V8")

func _input(e):
    if not e is InputEventKey or not e.pressed or e.echo:return
    if e.keycode==KEY_R:pending=0
    if not site.cannon.enabled() or e.keycode<KEY_1 or e.keycode>KEY_6:return
    get_viewport().set_input_as_handled()
    if field.guards.is_empty():
        field.sandbox.notice("按 R 恢复测试靶机")
        return
    var n:int=e.keycode-KEY_0
    pending=2 if n==5 else 0
    until_next=.176
    inject(n)

func _process(dt):
    visible=site.cannon.enabled() and not site.hidden
    if not site.cannon.enabled() or field.guards.is_empty():pending=0
    if not pending:return
    until_next-=dt
    if until_next<=0.:
        inject(5)
        pending-=1
        until_next+=.176

func inject(n:int):
    var xf:Transform3D=site.rig.armor_frame().global_transform
    var part:="Welded"
    var local:=Vector3(2.,.67,0.)
    var line:=Vector3.LEFT
    var normal:=Vector3.RIGHT
    match n:
        2,4:
            xf=site.rig.frame.global_transform
            part="L_Bank" if n==2 else "R_Bank"
            local=xf.affine_inverse()*site.rig.members[part].global_position
            line=Vector3(1.,-.1,0.).normalized() if n==2 else Vector3.DOWN
            normal=Vector3.UP
        3:
            local=Vector3(-.75,1.85,0.)
            line=Vector3.DOWN
            normal=Vector3.UP
        5:
            local=Vector3(.1,.74,-1.6)
            line=Vector3.BACK
            normal=Vector3.FORWARD
        6:
            local=Vector3(-2.,.6,0.)
            line=Vector3.RIGHT
            normal=Vector3.LEFT
    var p:=xf*local
    var d:=xf.basis*line
    field.incoming.append({"piece":part,"distance":30.,"point":p,"start":p-d*30.,
        "dir":d,"normal":xf.basis*normal,"hit":true,"id":field.PLAYER,"source":0})
