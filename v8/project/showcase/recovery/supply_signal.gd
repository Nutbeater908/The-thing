extends "../bay/console/signal.gd"
## Same section masks and dot ROM as assembly. The screen follows the viewed part.
const CANNON=preload("kit/b8b_profile.png")
var shop

func _ready():
    configure(shop.h)

func crt_diagram()->Rect2:
    return Rect2(18,53,328,128)

func _draw():
    if not shop or shop.id.is_empty():return
    var key:String=shop.unit().slots[shop.slot] if shop.original else shop.id
    var item=shop.Supply.find(key)
    var where:String=shop.slot
    draw_rect(Rect2(24,15,55,26),_ink(.94))
    _type(32,37,"SET" if shop.original else "FIT",24,.01)
    _type(91,37,shop.h.short_label(key))
    var legend:String=shop.Supply.LABELS[where]
    _type(338-dots.measure(legend,16),36,legend,16,.83)
    _rule(23,49,341,49,.78,1.4)
    for x in range(40,336,16):
        for y in range(66,181,16):draw_rect(Rect2(x,y,1.6,1.6),_ink(.26))
    for x in [24,340]:
        for y in [61,180]:
            _rule(x,y,x+(15 if x<100 else -15),y,.85,1.7)
            _rule(x,y,x,y+(14 if y<100 else -14),.85,1.7)
        for j in 7:_rule(x,78+j*14,x+(4 if x<100 else -4),78+j*14,.5)
    if not item:
        _type(156,130,"空置")
        return
    if where in shop.Supply.MOUNTS:
        if item.is_missile():Rack.draw(self,Rect2(91,65,182,88),_ink(.95))
        else:draw_texture_rect(CANNON,Rect2(40,78,284,77),false)
        _type(44,174,item.primary.label if item.primary else "",16,.8)
        var detail:="双联 / 2 枚" if item.is_missile() else "%d RPM"%item.rpm
        _type(321-dots.measure(detail,16),174,detail,16,.8)
    elif where=="armor":
        # Plan view faces right, stroke widths follow the selected armor.
        var hull=PackedVector2Array([Vector2(102,82),Vector2(223,82),Vector2(256,96),Vector2(256,146),Vector2(223,160),Vector2(102,160),Vector2(90,148),Vector2(90,94),Vector2(102,82)])
        draw_polyline(hull,_ink(.55),1.4,true)
        var f:float=item.front*.16
        var s:float=item.side*.16
        var r:float=item.rear*.16
        _rule(254-f*.5,97,254-f*.5,145,.97,f)
        _rule(92+r*.5,96,92+r*.5,146,.88,r)
        for y in [84+s*.5,158-s*.5]:_rule(104,y,221,y,.86,s)
        _rule(112,121,240,121,.36)
        _rule(177,96,177,146,.36)
        _type(134,116,"侧 %d"%item.side,24)
        _type(39,130,"%d"%item.rear,24)
        _type(282,130,"%d"%item.front,24)
        _type(167,143,"MM",16,.74)
    else:
        parts.clear()
        _section(where,key,0)
        if parts.is_empty():return
        var k=minf(263./bounds.size.x,116./bounds.size.y)
        var p:Vector2=Vector2(182,121)-bounds.get_center()*k
        for piece in parts:
            var b:Rect2=piece[1]
            draw_texture_rect(piece[0],Rect2(p+b.position*k,b.size*k),false,_ink(.96))
