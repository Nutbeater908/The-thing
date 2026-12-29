extends Control
# One orthographic plate. The first 40 source units hold lens patches and trim.
# Use the existing viewport's canvas transform, including fractional high DPI.
const ATLAS = "res://showcase/combat/jy04/deck.png"
var sheet:Texture2D
var readout
var dial
var hud
var edge_tint:=Color.WHITE
var active:=false
var base:=Vector2.ZERO
var k:=1.0
var extension:=0.0
var weather:=-1
var glass:=ColorRect.new()

func attach(owner_hud):
    hud=owner_hud
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    hud.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    sheet=load(ATLAS)
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
    glass.mouse_filter=Control.MOUSE_FILTER_IGNORE
    glass.material=ShaderMaterial.new()
    glass.material.shader=preload("glass.gdshader")
    hud.add_child(glass)
    glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    glass.show_behind_parent=true
    readout=preload("telemetry.gd").new()
    dial=preload("speed.gd").new()
    for part in [readout,dial]:
        part.deck=self
        add_child(part)
    resized.connect(layout)
    layout()

func layout():
    if not readout or size.x<1.0 or size.y<1.0:return
    k=minf(size.x/1280.0,size.y/720.0)
    extension=maxf(0.0,size.x/k-1280.)
    base=Vector2(0,size.y-k*200.)
    for part in [readout,dial]:
        part.position=base+Vector2(extension*k*.5,0.)
        part.scale=Vector2.ONE*k
        part.queue_redraw()
    queue_redraw()

func sync_panel(on:bool,dt:float):
    if on!=active or visible!=on:
        visible=on
        active=on
        if on:readout.refresh=0.
    glass.visible=on
    if not on or not is_visible_in_tree():return
    var temp:int=hud.site.weather if hud.control.yard else 2
    if temp!=weather:
        weather=temp
        edge_tint=[Color("ffe1bd"),Color("c6c6c6"),Color("d6d9dc"),Color("808c9c")][weather]
        queue_redraw()
    dial.sync(hud.site.rig.drive.length(),dt)
    readout.sync(dt)

func section(x:float,width:float,offset:float=0.):
    draw_texture_rect_region(sheet,Rect2(x+offset,0,width,200),Rect2(x*2,80,width*2,400),edge_tint)

func rim(a:Vector2,b:Vector2):
    var length:=a.distance_to(b)
    var slices:=ceili(length/565.)
    var l:=length/slices
    draw_set_transform(a,a.angle_to_point(b),Vector2.ONE*k)
    for j in slices:
        draw_texture_rect_region(sheet,Rect2(j*l/k,-7,l/k+.35,14),Rect2(6,14,1380,52),edge_tint)

func _draw():
    if not sheet or k<=0:return
    var c:=Color("0e100f")
    var f:=k*37.
    var r:=k*5.
    draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(f,0),Vector2(0,f)]),c)
    draw_colored_polygon(PackedVector2Array([Vector2(size.x,0),Vector2(size.x-f,0),Vector2(size.x,f)]),c)
    rim(Vector2(r,base.y+17*k),Vector2(r,37*k))
    rim(Vector2(r,39*k),Vector2(38*k,r))
    rim(Vector2(35*k,r),Vector2(size.x-35*k,r))
    rim(Vector2(size.x-38*k,r),Vector2(size.x-r,39*k))
    rim(Vector2(size.x-r,37*k),Vector2(size.x-r,base.y+17*k))
    draw_set_transform(base,0,Vector2.ONE*k)
    # Slide a whole module into the centre. Only the outer grille may repeat.
    var gap:=extension*.5
    if gap>.01:
        var n:=ceili(gap/91.)
        for i in n:
            for x in [0.,1280.+gap]:
                draw_texture_rect_region(sheet,Rect2(x+i*gap/n,0,gap/n+.3,200),Rect2(2474,80,84,400),edge_tint)
    section(0.,1280.,gap)
    draw_set_transform(Vector2.ZERO)
