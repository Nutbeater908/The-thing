extends Control
## Five-position tally. The displayed movement never mutates the host's actual balance.
signal settled(amount:int)

const FRAMES = preload("housing_0.png")
const BANDS = preload("digits_0.png")
const DESIGN_SIZE := Vector2(288,86)
const PITCH := 42.0
const HEIGHT := 56.0
const PLACES := [10000,1000,100,10,1]
const style:int = 0
var number:int = 0
var moving := false
var _time := 0.
var _from := PackedFloat32Array([0,0,0,0,0])
var _phase := PackedFloat32Array([0,0,0,0,0])
var _travel := PackedFloat32Array([0,0,0,0,0])

func _ready():
    set_process(moving)

func set_style(_index:int):
    pass

func set_number(amount:int, animate:bool = true):
    var next := clampi(amount,0,99999)
    if animate and number==next:return
    var signum := 1. if next>=number else -1.
    moving = animate
    _time = 0.
    for i in 5:
        var dest := floori(float(next)/PLACES[i])%10
        _from[i] = fposmod(_phase[i],10.)
        _travel[i] = fposmod((dest-_from[i])*signum,10.)*signum
        if abs(next-number)>=10*PLACES[i] and absf(_travel[i])<4:
            _travel[i]+=signum*10.
        if not moving:_phase[i]=dest
    number = next
    set_process(moving)
    queue_redraw()

func _process(dt:float):
    _time+=dt
    var done:=true
    for i in 5:
        if _travel[i]==0.:continue
        var elapsed:=_time-.035*(4-i)
        var ratio:=clampf(elapsed/(.2+.047*absf(_travel[i])),0.,1.)
        if ratio>=1.:
            _phase[i]=floori(float(number)/PLACES[i])%10
        else:
            done=false
            _phase[i]=_from[i]+_travel[i]*smoothstep(0.,1.,ratio)
    queue_redraw()
    if done:
        moving=false
        set_process(false)
        settled.emit(number)

func _tile(x:float,digit:int,y0:float,y1:float,top:float,bottom:float,light:=1.):
    if bottom-top<.01:return
    var band:Texture2D=BANDS
    var width:=float(band.get_width())/10.
    var height:=float(band.get_height())
    var source:=Rect2(posmod(digit,10)*width,y0*height,width,(y1-y0)*height)
    var target:=Rect2(x,15+top*HEIGHT,PITCH,(bottom-top)*HEIGHT)
    draw_texture_rect_region(band,target,source,Color(light,light,light,1.))

func _draw():
    draw_set_transform(Vector2.ZERO,0.,size/DESIGN_SIZE)
    for i in 5:
        var x:=39.+PITCH*i
        var d:=floori(_phase[i])
        var t:=_phase[i]-d
        if t<.001:
            _tile(x,d,0.,1.,0.,1.)
        elif style<2:
            _tile(x,d,t,1.,0.,1.-t)
            _tile(x,d+1,0.,t,1.-t,1.)
        else:
            # Split leaves pivot around the centre pin. The back of each falling
            # leaf carries the bottom of the next number.
            _tile(x,d+1,0.,.5,0.,.5)
            _tile(x,d,.5,1.,.5,1.)
            var h:=cos(t*PI)*.5
            if h>0.:
                _tile(x,d,0.,.5,.5-h,.5,.51+.98*h)
            else:
                _tile(x,d+1,.5,1.,.5,.5-h,.61-.78*h)
    draw_texture_rect(FRAMES,Rect2(Vector2.ZERO,DESIGN_SIZE),false)
    draw_set_transform(Vector2.ZERO)
