extends RefCounted
## Two beds share the chassis' factory/cabin acoustics. Vent locations match
## the visible steam stacks in south/art.gd. Voices belong to the mixer so
## pausing and freeing a battle use the existing audio lifecycle.
const VENTS:=[
    Vector3(150.,18.23,55.5), Vector3(43.,8.34,89.9), Vector3(118.,14.04,101.),
    Vector3(64.,10.13,114.7), Vector3(59.4,19.84,109.), Vector3(97.5,19.84,107.),
    Vector3(77.,1.8,100.), Vector3(60.,4.42,90.), Vector3(83.,2.,60.)]
const ROOT:="res://showcase/drive/space/mill/"
var beds:Array[AudioStreamPlayer]=[]
var vents:Array=[]
var scan:=0.
var gain:=0.

func _init(mixer):
    for key in ["yard","hall"]:
        var player:=AudioStreamPlayer.new()
        player.name="Mill_"+key
        player.stream=load(ROOT+key+".wav")
        player.bus=mixer.space.room
        player.volume_db=-80.
        mixer.add_child(player)
        beds.append(player)
    var steam:AudioStream=load(ROOT+"vent.wav")
    for i in VENTS.size():
        var player:=AudioStreamPlayer3D.new()
        player.name="Pipe_"+str(i)
        player.bus=mixer.space.room
        player.stream=steam
        player.max_distance=29.
        player.unit_size=6.
        player.max_db=-3.
        player.pitch_scale=.958+float((i*5)%9)*.011
        player.volume_db=-80.
        mixer.add_child(player)
        player.global_position=VENTS[i]
        vents.append({"voice":player,"active":false,"target":0.,"mix":0.,"offset":fmod(.361+i*.618,1.)*steam.get_length()})

func tick(mixer,dt:float):
    var world=mixer.world
    var s=mixer.space
    var active:bool=mixer.cfg.audio_enabled and s.enabled
    var smooth:=1.-exp(-minf(dt,.1)*6.)
    gain=lerpf(gain,float(active),smooth)
    if not active and gain<.001:
        for p in beds:
            if p.playing:p.stop()
        for item in vents:
            if item.voice.playing:item.voice.stop()
            item.mix=0.
        scan=0.
        return
    # The camera can stand outdoors when the player is under a roof.
    var inside:=clampf(float(s.wet),0.,1.)
    var level:float=gain*db_to_linear(mixer.cfg.mill_db-5.*s.cabin)
    for i in beds.size():
        var p:=beds[i]
        if not p.playing:p.play()
        var amount:=sqrt(inside if i else 1.-inside)
        p.volume_db=linear_to_db(maxf(.0001,level*amount))
    scan-=dt
    if scan<=0.:
        scan=.21
        var ear:Vector3=world.cam.global_position
        for item in vents:
            var point:Vector3=item.voice.global_position
            var delta:=point-ear
            var dist:=delta.length()
            item.active=dist<(29. if item.active else 27.)
            item.target=0.
            if item.active:
                var blocked:bool=dist>.6 and world.cannon.field.scenery(ear,delta.normalized(),dist-.5).hit
                item.target=.24 if blocked else 1.
    for item in vents:
        var vent:AudioStreamPlayer3D=item.voice
        if item.active and not vent.playing:vent.play(item.offset)
        if not vent.playing:continue
        item.mix=lerpf(item.mix,item.target,smooth)
        vent.volume_db=linear_to_db(maxf(.0001,level*item.mix*1.12))
        if not item.active and item.mix<.01:vent.stop()
