extends Node3D
## Independent from drive loops and external reverberation. Never schedule
## an entire recording of a volley: each resolved shot owns its own attack.
const COUNTS:={"stop":3,"glance":2,"breach":3,"rattle":2,"chips":2}
const PRIMARY:=7
const CAP:=12
var cfg
var world
var clips:Dictionary={}
var index:Dictionary={}
var voices:Array=[]
var queue:Array=[]
var age:=5.
var source:="fallback"
var since_rattle:=5.
var primaries:=0
var secondary:=0

func setup(site,settings):
    world=site
    cfg=settings
    for key in COUNTS:clips[key]=cfg.get(key)
    if COUNTS.keys().all(func(k):return not clips[k].is_empty() and not clips[k].has(null)):
        source="embedded"
    else:
        for key in COUNTS:clips[key]=[]

func reset():
    for voice in voices:voice.stop()
    queue.clear()
    age=5.
    since_rattle=5.

func pick(key:String):
    var list:Array=clips[key]
    if list.is_empty():return null
    var n:int=index.get(key,0)
    index[key]=(n+1)%list.size()
    return list[n]

func voice_for(main:bool):
    var first:=0 if main else PRIMARY
    var last:=PRIMARY if main else CAP
    for i in range(first,last):
        if voices.size()<=i:
            while voices.size()<=i:
                var p:=AudioStreamPlayer3D.new()
                p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
                add_child(p)
                voices.append(p)
        if not voices[i].playing:return voices[i]
    if not main:return null
    return voices[primaries%PRIMARY]

func play_layer(key:String,point:Vector2,db:float,old:AudioStream=null):
    var main:=key not in ["rattle","chips"]
    var clip:AudioStream=pick(key)
    var fallback:=not clip
    if fallback:clip=old
    if not clip:return
    var p:AudioStreamPlayer3D=voice_for(main)
    if not p:return
    p.stop()
    p.stream=clip
    p.pitch_scale=.62 if fallback else 1.
    p.volume_db=db+(-4. if fallback else 0.)
    # Place the shot around the listener. Direction already accounts for free look.
    var h:float=point.x*cfg.directionality
    global_transform=world.cam.global_transform
    var depth:=sqrt(maxf(.05,1.-h*h))
    p.position=Vector3(h,0.,depth if point.y>.25 else -depth)
    p.play()
    if main:primaries+=1
    else:secondary+=1

func strike(e:Dictionary,point:Vector2,old:AudioStream):
    if not cfg.audio_enabled:return
    var db:float=cfg.hit_db+(cfg.outside_db if world.view!=1 else 0.)
    # The files already carry the difference between a scrape and a solid blow.
    db+=linear_to_db(clampf(.62+.38*e.force,.5,1.))
    var dense:=age<.145
    var fast:=age<.235
    age=0.
    play_layer(e.sound,point,db-3. if dense else db,old)
    if source=="fallback":return
    var breach:bool=e.sound=="breach"
    if e.rattle and not dense and (breach or since_rattle>=cfg.rattle_interval):
        since_rattle=0.
        var delay:float=cfg.breach_rattle_delay if breach else cfg.rattle_delay
        queue.append({"key":"rattle","point":point*.44,"db":db-1. if fast else db,"left":delay})
    if e.chips:
        queue.append({"key":"chips","point":point*(-.23),"db":db-3. if fast else db,"left":cfg.chips_delay})

func tick(dt:float):
    # Keep short tails with the listener during a sprint or a camera change.
    if not voices.is_empty():global_transform=world.cam.global_transform
    since_rattle+=dt
    age+=dt
    for i in range(queue.size()-1,-1,-1):
        var q:Dictionary=queue[i]
        q.left-=dt
        if q.left<=0.:
            if cfg.audio_enabled:play_layer(q.key,q.point,q.db)
            queue.remove_at(i)
