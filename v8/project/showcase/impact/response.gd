extends Node
## Observe the resolved player hit, never a prediction, orbital camera or an AI seat.
var world
var cfg=preload("default.tres").duplicate()
var sound=preload("cabin_audio.gd").new()
var layer:=CanvasLayer.new()
var panels:Array=[]
var active:Array=[]
var owner_rig
var serial:=0
var last:Dictionary={}
var fatal:=false

func setup(site):
    world=site
    add_child(sound)
    sound.setup(site,cfg)
    layer.layer=6
    add_child(layer)
    for i in 3:
        var rect:=ColorRect.new()
        rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
        rect.material=ShaderMaterial.new()
        rect.material.shader=preload("glass.gdshader")
        layer.add_child(rect)
        rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        rect.hide()
        panels.append(rect)

func reset():
    active.clear()
    for panel in panels:panel.hide()
    sound.reset()
    owner_rig=null
    last={}
    fatal=false

func describe(rig,report:Dictionary,h:Dictionary)->Dictionary:
    if report.pen<=0.:return {}
    var hull:bool=h.piece=="Welded"
    var through:bool=report.has("segment_end")
    var damage:=false
    for event in report.events:
        if event.after>event.before:damage=true
    var kind:=0
    var key:="stop"
    if report.result=="跳弹":
        kind=2
        key="glance"
    elif through:
        kind=4 if damage else 3
        key="breach"
    elif hull and report.result=="未击穿":kind=1
    # External hip, gun or leg hits travel through the frame, not the cabin wall.
    var ratio:=clampf(report.pen/maxf(.01,report.required),0.,1.)
    var force:=.53+.36*ratio
    if through:force=1. if damage else .85
    elif kind==2:force=.57
    if not hull:force*=.76 if damage else .60
    var offset:Vector3=rig.armor_frame().global_basis*(report.entry-Vector3(0.,.38,0.))
    if offset.length_squared()<.01:offset=-h.dir
    return {"kind":kind,"sound":key,"force":force,"offset":offset.normalized(),
        "rattle":kind!=2 and (damage or force>.66),"chips":through and damage}

func bearing(v:Vector3)->Vector2:
    var right:Vector3=world.cam.global_basis.x
    right.y=0.
    right=right.normalized()
    var forward:=Vector3.UP.cross(right)
    var flat:=Vector2(v.dot(right),-v.dot(forward))
    if v.y>.72:flat.y=-1.
    if v.y<-.72:flat.y+=.18
    return flat.normalized() if flat.length_squared()>.001 else Vector2.UP

func accept(rig,report:Dictionary,h:Dictionary,old:AudioStream):
    if rig!=world.rig or not world.captured:return
    var event:=describe(rig,report,h)
    if event.is_empty():return
    if owner_rig!=rig:reset()
    owner_rig=rig
    serial+=1
    event.age=0.
    event.id=serial
    last=event
    var axis:=bearing(event.offset)
    sound.strike(event,axis,old)
    # Reinforce a repeated contact without whitening the whole edge in a burst.
    for i in range(active.size()-1,-1,-1):
        if active[i].offset.dot(event.offset)>.69:active.remove_at(i)
    active.push_front(event)
    if active.size()>panels.size():active.pop_back()
    fatal=rig.armor.inactive()
    draw_edges()

func draw_edges():
    var cabin:bool=world.view==1
    var strength:float=cfg.cockpit_gain if cabin else cfg.chase_gain
    var zoom:bool=world.cannon.field.zoom
    if zoom:strength*=cfg.zoom_gain
    for i in panels.size():
        var rect:ColorRect=panels[i]
        if i>=active.size() or strength<=0.:
            rect.hide()
            continue
        var e:Dictionary=active[i]
        var amount:=1.-smoothstep(.016,cfg.decay,e.age)
        var mat:ShaderMaterial=rect.material
        mat.set_shader_parameter("bearing",bearing(e.offset))
        mat.set_shader_parameter("age",e.age)
        mat.set_shader_parameter("phase",float(e.id%31))
        mat.set_shader_parameter("kind",e.kind)
        mat.set_shader_parameter("level",amount*strength*e.force)
        rect.show()

func tick(dt:float,freeze:bool):
    if owner_rig and (world.rig!=owner_rig or not world.captured or freeze):
        # The lethal attack can finish under the deployment screen. No queued
        # fragments or visual state cross over into a replacement vehicle.
        if fatal and not world.captured and owner_rig==world.rig:
            active.clear()
            sound.queue.clear()
            for panel in panels:panel.hide()
            return
        reset()
    if freeze:return
    sound.tick(dt)
    if active.is_empty():return
    for i in range(active.size()-1,-1,-1):
        active[i].age+=dt
        if active[i].age>=cfg.decay:active.remove_at(i)
    draw_edges()
