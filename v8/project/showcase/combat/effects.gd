extends Node3D
var profile
var voice:=AudioStreamPlayer.new()
var flash:=Node3D.new()
var lamp:=OmniLight3D.new()
var flash_left:=0.
var flashes:=0
var burst:Array=[]
var rng:=RandomNumberGenerator.new()
var unit:=SphereMesh.new()
var gun
var elapsed:=0.

var remote:=false
var paired:=false
var spatial_voices

func _one_shot(report:bool)->AudioStreamPlayer3D:
    if spatial_voices:return spatial_voices.take(report)
    var player:=AudioStreamPlayer3D.new()
    player.finished.connect(player.queue_free)
    add_child(player)
    return player

func setup(mount,cfg,is_enemy:=false,double_mount:=false):
    paired=double_mount
    profile=cfg
    remote=is_enemy
    gun=mount
    unit.radial_segments=8
    unit.rings=4
    voice.stream=profile.shot if profile else null
    voice.max_polyphony=6
    voice.pitch_scale=profile.shot_pitch if profile else 1.
    voice.volume_db=-6. if paired else -3.
    add_child(voice)
    add_child(flash)
    flash.add_child(lamp)
    lamp.omni_range=5.
    lamp.light_color=profile.flash_color if profile else Color.WHITE
    for i in 10:
        var ob:=blob(flash,Color("fffcd9") if i<3 else Color("ffa838"),true)
        var ang:=TAU*i/7.
        var dx:=.32 if i==0 else rng.randf_range(.07,.27)
        ob.position=Vector3(dx,0.,0.)
        ob.scale=Vector3(dx*2.7,.105,.142) if i!=0 else Vector3(1.04,.19,.24)
        if i>0:
            ob.basis=Basis(Vector3.RIGHT,ang)*Basis(Vector3.BACK,rng.randf_range(.04,.70))*ob.basis
            ob.position+=ob.basis.x*.24
    flash.hide()

func blob(parent:Node,c:Color,bright:bool)->MeshInstance3D:
    var ob:=MeshInstance3D.new()
    ob.mesh=unit
    ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat:=StandardMaterial3D.new()
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color=c
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    if bright:mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
    ob.material_override=mat
    parent.add_child(ob)
    return ob

func round_out(hit:Dictionary):
    flashes+=1
    var obs=gun.carrier.get("feedback") if gun.carrier else null
    var space=obs.stage.mixer.space if obs else null
    var report_bus=space.gun_bus(gun,remote) if space else &"Master"
    if remote:
        if not spatial_voices or spatial_voices.available(true):
            var report:=_one_shot(true)
            report.bus=report_bus
            report.stream=profile.shot
            report.volume_db=-7. if paired else -4.
            report.unit_size=17.
            report.max_db=-5.
            report.pitch_scale=profile.shot_pitch if profile else 1.
            report.attenuation_filter_cutoff_hz=7400.
            report.global_position=gun.muzzle()
            report.play()
    elif not spatial_voices or not voice.playing or AudioServer.get_time_since_last_mix()<.5:
        voice.bus=report_bus
        voice.play()

    flash_left=profile.flash_seconds
    flash.rotation.x=rng.randf_range(0.,TAU)
    flash.show()
    cloud(gun.muzzle(),gun.line(),false)
    if hit.hit:arrival(hit)

func arrival(hit:Dictionary):
    var obs=gun.carrier.get("feedback") if gun.carrier else null
    var space=obs.stage.mixer.space if obs else null
    # Battle pilots occupy an ordinary target slot. Their sound is emitted
    # once by the armor resolver, just like the separate range player.
    var pilot_hit:bool=hit.id==-2
    if remote and obs and hit.id>=0:
        var site=obs.stage.world
        var field=site.cannon.field
        pilot_hit=field.shared_roster and site.captured and hit.id<field.walkers.size() and field.walkers[hit.id].node==site.rig
    var he:bool=profile!=null and profile.cartridge(hit.get("proof",false)).high_explosive
    if he:_burst_cloud(hit.point,hit.normal,pilot_hit,hit.id<0 and hit.normal.y>.7 and not hit.has("debris"))
    if remote and pilot_hit:
        if not he:cloud(hit.point,hit.normal,true,false,true)
        return
    var soil:bool=hit.id<0 and hit.normal.y>.7 and not hit.has("debris")
    if not spatial_voices or spatial_voices.available(false):
        var sound:=_one_shot(false)
        sound.bus=space.room if space and space.enabled else &"Master"
        sound.stream=profile.ground_hit if soil else profile.metal_hit
        sound.volume_db=-11. if he else -15.
        sound.unit_size=10. if he else 6.
        sound.max_db=-9. if he else -12.
        sound.pitch_scale=.66 if he else .9
        sound.global_position=hit.point
        sound.play()
    if he:return
    cloud(hit.point,hit.normal,true,soil)
    var light:=OmniLight3D.new()
    add_child(light)
    light.position=hit.point+hit.normal*.35
    light.light_color=Color("ffbf79")
    light.omni_range=2.6
    light.light_energy=3.
    var tween:=light.create_tween()
    tween.tween_property(light,"light_energy",0.,.135)
    tween.tween_callback(light.queue_free)

static var he_quads:MultiMesh

func _burst_cloud(p:Vector3,n:Vector3,on_pilot:bool,soil:bool):
    # One shared batch, twelve dust puffs, six flashes and twenty hot chips.
    # The shader moves them from a single impact point using the gun clock.
    if he_quads==null:
        he_quads=MultiMesh.new()
        he_quads.transform_format=MultiMesh.TRANSFORM_3D
        he_quads.mesh=QuadMesh.new()
        he_quads.instance_count=38
        for i in he_quads.instance_count:he_quads.set_instance_transform(i,Transform3D.IDENTITY)
        he_quads.custom_aabb=AABB(Vector3.ONE*-6.,Vector3.ONE*12.)
    var ob:=MultiMeshInstance3D.new()
    ob.multimesh=he_quads
    ob.position=p+n*.07
    ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat:=ShaderMaterial.new()
    mat.shader=preload("he_cloud.gdshader")
    mat.set_shader_parameter("surface_axis",n.normalized())
    mat.set_shader_parameter("seed",rng.randf_range(0.,39.))
    mat.set_shader_parameter("soil",soil)
    mat.set_shader_parameter("on_pilot",on_pilot)
    ob.material_override=mat
    add_child(ob)
    var light:OmniLight3D
    if not on_pilot:
        light=OmniLight3D.new()
        ob.add_child(light)
        light.position=n*.28
        light.light_color=Color("ffbf79")
        light.omni_range=6.
        light.light_energy=8.
    burst.append({"ob":ob,"life":1.14,"ttl":1.14,"explosion":mat,"light":light})

func cloud(p:Vector3,n:Vector3,impact:bool,soil:=false,on_pilot:=false):
    for i in (18 if impact else 5):
        var spark:bool=i>=5
        var life:=rng.randf_range(.087,.23) if spark else rng.randf_range(.22,.51)
        var c:=Color("ffd179") if spark else (Color("92816c") if soil else Color("adaaa1"))
        var ob:=blob(self,c,spark)
        ob.position=p+n*.12
        var v:=Vector3(rng.randfn(),rng.randfn(),rng.randfn())+n*1.8
        if spark:
            v*=rng.randf_range(1.6,4.1)
            ob.basis=Basis(Quaternion(Vector3.UP,v.normalized()))
        else:v=v*.56+Vector3.UP
        burst.append({"ob":ob,"v":v,"life":life,"ttl":life,"spark":spark,"on_pilot":on_pilot})

func clear_all():
    voice.stop()
    voice.volume_db=-6. if paired else -3.
    flash_left=0.
    flash.hide()
    flashes=0
    burst.clear()
    for child in get_children():
        if child==flash or child==voice:continue
        if child is AudioStreamPlayer3D:child.stop()
        if child is Node3D:child.hide()
        child.queue_free()

func fade_out(elapsed_time:float):
    var db:float=-48.*smoothstep(.14,.60,elapsed_time)
    voice.volume_db=(-6. if paired else -3.)+db
    for obj in get_children():
        if obj is AudioStreamPlayer3D:obj.volume_db=minf(obj.volume_db,-4.+db)

func tick(dt:float):
    if flash_left>0.:
        flash.global_transform=Transform3D(gun.carriage.global_basis*Basis(Vector3.RIGHT,flashes*2.1),gun.muzzle())
        var t:float=flash_left/profile.flash_seconds
        flash.scale=Vector3.ONE*(.5+t*.74)*(1.8 if profile.is_pod() else 1.)
        lamp.light_energy=5.*t
        flash_left=maxf(0.,flash_left-dt)
    else:flash.hide()
    for i in range(burst.size()-1,-1,-1):
        var b:Dictionary=burst[i]
        b.ttl-=dt
        if b.ttl<=0.:
            b.ob.queue_free()
            burst.remove_at(i)
            continue
        if b.has("explosion"):
            var age:float=b.life-b.ttl
            b.explosion.set_shader_parameter("age",age)
            if b.light:
                b.light.light_energy=8.*(1.-smoothstep(.016,.136,age))
                if age>=.136:
                    b.light.queue_free()
                    b.light=null
            continue
        var obj:MeshInstance3D=b.ob
        var a:float=b.ttl/b.life
        if b.spark:b.v.y-=dt*11.
        obj.position+=b.v*dt
        obj.scale=Vector3(.045,.14+.22*a,.045) if b.spark else Vector3.ONE*(.11+.58*(1.-a))
        # Limit apparent size for sparks just outside the cockpit. Keep the reticle clear.
        var opacity:=1.
        if b.on_pilot:
            var cam:=get_viewport().get_camera_3d()
            if cam:
                var rel:Vector3=cam.to_local(obj.global_position)
                if rel.z> -5.:
                    obj.visible=rel.z<-.32 and Vector2(rel.x,rel.y).length()>-.118*rel.z
                    obj.scale*=clampf(-rel.z*.135,.04,.65)
                    opacity=.44 if b.spark else .12
        obj.material_override.albedo_color.a=a*(1. if b.spark else .24)*opacity
