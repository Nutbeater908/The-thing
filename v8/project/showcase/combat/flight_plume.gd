extends RefCounted
## Cosmetic effects live in the arena, independent of the current pilot camera.
var motes:Array=[]
var radial:GradientTexture2D
var rng:=RandomNumberGenerator.new()
var voices:Array[AudioStreamPlayer3D]=[]
var suspended:=false
const MOTOR_DB:=-7.

func set_paused(value:bool):
    if value==suspended:return
    suspended=value
    for voice in voices:voice.stream_paused=value

func _forget(voice:AudioStreamPlayer3D):
    voices.erase(voice)

func clear():
    for voice in voices:
        voice.stop()
        voice.queue_free()
    voices.clear()
    for p in motes:
        if is_instance_valid(p.node):p.node.free()
    motes.clear()

func _sprite(parent:Node3D,p:Vector3,tint:Color,width:float,glowing:bool)->Sprite3D:
    if not radial:
        var grad:=Gradient.new()
        grad.offsets=PackedFloat32Array([0.,.2,.52,.82,1.])
        grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.88),Color(1,1,1,.35),Color(1,1,1,.07),Color(1,1,1,0)])
        radial=GradientTexture2D.new()
        radial.width=64
        radial.height=64
        radial.gradient=grad
        radial.fill=GradientTexture2D.FILL_RADIAL
        radial.fill_from=Vector2(.5,.5)
        radial.fill_to=Vector2(1.,.5)
    var s:=Sprite3D.new()
    s.texture=radial
    s.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    s.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    s.pixel_size=width/64.
    s.modulate=tint
    if glowing:s.render_priority=3
    parent.add_child(s)
    s.position=p
    return s

func puff(parent:Node3D,at:Vector3,tint:Color,from:float,to:float,ttl:float,v:Vector3,hot:=false):
    var ob:=_sprite(parent,at,tint,from,hot)
    motes.append({"node":ob,"a":from,"b":to,"v":v,"age":0.,"ttl":ttl,"alpha":tint.a})

# The active camera is the 3D listener. The factory bus already supplies a
# continuously blended cabin filter and reflections when spatial sound is on.
func _sound(field,at:Vector3,stream:AudioStream,pitch:float,level:float,near_m:float,body:Node3D=null)->AudioStreamPlayer3D:
    if not stream:return null
    var obs=field.world.rig.feedback if field.world.rig else null
    var space=obs.stage.mixer.space if obs else null
    var audio:=AudioStreamPlayer3D.new()
    if space and space.enabled:audio.bus=space.room
    audio.stream=stream
    audio.unit_size=near_m
    audio.max_db=level
    audio.volume_db=level
    audio.pitch_scale=pitch
    audio.panning_strength=.72
    audio.attenuation_filter_cutoff_hz=7500.
    if body:
        body.add_child(audio)
    else:
        field.add_child(audio)
        audio.global_position=at
        audio.finished.connect(audio.queue_free)
    voices.append(audio)
    audio.tree_exiting.connect(_forget.bind(audio),CONNECT_ONE_SHOT)
    audio.play()
    if suspended:audio.stream_paused=true
    return audio

func retire(m:Dictionary):
    m.model.hide()
    if is_instance_valid(m.get("motor")):
        # Keep the hidden source for a brief release on the same pausable FX clock.
        motes.append({"node":m.model,"motor":m.motor,"age":0.,"ttl":.036,"level":m.motor.volume_db})
    else:m.model.queue_free()

func depart(field,m:Dictionary):
    var rear:Vector3=m.start-m.dir*m.offset
    var parent:Node3D=m.model
    var back:=Vector3.LEFT*(float(m.offset)+.05)
    _sprite(parent,back,Color(1.6,.36,.04,.72),.97,true)
    _sprite(parent,back+Vector3.LEFT*.05,Color(2.,1.7,.91,1.),.27,true)
    puff(field,rear,Color(1.8,.79,.25,.86),.8,1.6,.16,-m.dir,true)
    for i in 7:
        var d:Vector3=-m.dir*rng.randf_range(.2,1.8)+Vector3.UP*rng.randf_range(.2,.7)
        puff(field,rear+Vector3.UP*rng.randf_range(-.22,.22),Color(.69,.67,.61,.23),.24,1.24,.74,d)
    _sound(field,m.start,m.cfg.shot,m.cfg.shot_pitch,-5.,15.)
    # Keep the motor on the flying mesh even if it loses its command link.
    # The launch transient stays at the hardpoint.
    m.motor=_sound(field,m.start,m.cfg.flight_loop,1.,-65.,13.,parent)

func trail(field,m:Dictionary,dt:float):
    if m.motor and m.motor.volume_db<MOTOR_DB:
        m.motor.volume_db=MOTOR_DB+linear_to_db(maxf(.001,smoothstep(0.,.045,m.elapsed)))
        m.motor.max_db=m.motor.volume_db
    m.smoke-=dt
    while m.smoke<=0.:
        var at:Vector3=m.pos-m.dir*(m.offset-m.smoke*m.cfg.missile_speed)
        var drift:=Vector3(rng.randf_range(-.15,.15),rng.randf_range(.12,.39),rng.randf_range(-.16,.16))
        puff(field,at,Color(.76,.76,.69,.37),.48,1.21,rng.randf_range(.58,.87),drift)
        m.smoke+=.013

func impact(field,m:Dictionary,h:Dictionary):
    var p:Vector3=h.point+h.normal*.16
    var earth:bool=h.id==-1 and h.normal.y>.7 and not h.has("debris")
    var tint:=Color(.51,.42,.32,.51) if earth else Color(.39,.40,.38,.47)
    for i in 13:
        var v:Vector3=Vector3(rng.randfn(),rng.randfn(),rng.randfn())+h.normal+Vector3.UP*.65
        puff(field,p,tint,.36,rng.randf_range(1.1,2.35),rng.randf_range(.51,1.13),v*.73)
        puff(field,p,Color(1.8,.84,.24,.96),.16,.025,rng.randf_range(.12,.29),v*3.,true)
    puff(field,p,Color(2.,.47,.08,.91),1.7,3.7,.24,h.normal*.75,true)
    puff(field,p,Color(2.,1.8,1.,1.),1.95,.5,.16,h.normal,true)
    var light:=OmniLight3D.new()
    light.omni_range=6.5
    light.light_color=Color("ffb660")
    light.light_energy=9.
    field.add_child(light)
    light.global_position=p+h.normal*.33
    motes.append({"node":light,"age":0.,"ttl":.23})
    # A direct strike on the occupied machine already triggers the pilot's
    # directional hull response. Leave headroom for the interior layer.
    var pilot:bool=h.id==field.PLAYER or (field.shared_roster and field.world.captured and h.id>=0 and field.walkers[h.id].node==field.world.rig)
    var gain:=-14. if pilot else -5.
    _sound(field,p,m.cfg.ground_hit if earth else m.cfg.metal_hit,1.,gain,21.)

func tick(dt:float):
    for i in range(motes.size()-1,-1,-1):
        var o:Dictionary=motes[i]
        o.age+=dt
        if o.age>=o.ttl:
            if o.has("motor"):o.motor.stop()
            o.node.queue_free()
            motes.remove_at(i)
            continue
        var t:float=o.age/o.ttl
        if o.has("motor"):
            o.motor.volume_db=o.level+linear_to_db(maxf(.001,1.-t))
            o.motor.max_db=o.motor.volume_db
        elif o.node is Light3D:
            o.node.light_energy=9.*(1.-t)*(1.-t)
        else:
            o.node.position+=o.v*dt
            o.node.pixel_size=lerpf(o.a,o.b,sqrt(t))/64.
            o.node.modulate.a=o.alpha*(1.-t)
